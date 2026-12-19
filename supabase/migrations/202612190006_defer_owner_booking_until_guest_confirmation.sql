-- Finalize the owner-facing booking lifecycle.
-- Initial reservation/add-on records are quote preparation only. The owner receives
-- the single complete booking notification and arrival/checkout reminders only after
-- the guest confirms the current unified quote.

create or replace function public.booking_owner_notifications()
returns trigger
language plpgsql
security definer
set search_path=public
as $$
declare
  v_owner uuid;
  v_title text;
  v_city text;
begin
  -- INSERT is intentionally silent: this is a preliminary quote request, not a
  -- completed booking. Separate grocery/wish quote notifications remain active.
  if tg_op='INSERT' then
    return new;
  end if;

  if tg_op='UPDATE'
    and (old.status is distinct from new.status
      or old.check_in is distinct from new.check_in
      or old.check_out is distinct from new.check_out) then
    select a.owner_id,a.title,a.city into v_owner,v_title,v_city
    from public.apartments a where a.id=new.apartment_id;

    perform public.enqueue_owner_notification(
      v_owner,new.id,
      'booking:update:'||new.id::text||':'||extract(epoch from new.updated_at)::bigint::text,
      'Изменение бронирования',
      'Статус или даты бронирования изменились: '||v_title||'. Новый статус: '||new.status::text,
      now(),
      jsonb_build_object('type','booking_changed','reservation_id',new.id,'status',new.status)
    );

    if new.status in ('cancelled','declined') then
      update public.owner_notification_queue
      set acknowledged_at=now()
      where reservation_id=new.id
        and (event_key like 'booking:reminder%' or event_key like 'booking:checkout%');
    elsif old.check_in is distinct from new.check_in or old.check_out is distinct from new.check_out then
      update public.owner_notification_queue
      set due_at=new.check_in-interval '24 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:reminder24:'||new.id::text;
      update public.owner_notification_queue
      set due_at=new.check_in-interval '3 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:reminder3:'||new.id::text;
      update public.owner_notification_queue
      set due_at=new.check_out-interval '2 hours',acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:checkout2:'||new.id::text;
      update public.owner_notification_queue
      set due_at=new.check_out,acknowledged_at=null,delivered_at=null
      where reservation_id=new.id and event_key='booking:checkout:'||new.id::text;
    end if;

    if new.status='checked_out' and old.status is distinct from new.status then
      insert into public.reservation_tasks(reservation_id,owner_id,title,details,due_at,status)
      values
        (new.id,v_owner,'Уборка квартиры','Убрать все помещения после выезда гостя.',now(),'pending'),
        (new.id,v_owner,'Смена белья и полотенец','Заменить постельное бельё и полотенца.',now(),'pending'),
        (new.id,v_owner,'Проверка квартиры','Проверить сантехнику, бытовую технику и комплектность.',now(),'pending'),
        (new.id,v_owner,'Пополнение запасов','Проверить расходники и заказанные продукты.',now(),'pending');
      perform public.enqueue_owner_notification(
        v_owner,new.id,'turnover:clean:'||new.id::text,
        'Начать подготовку квартиры',
        'Гость отмечен как выехавший. Уборка, смена белья, проверка техники и пополнение запасов: '||v_title,
        now(),jsonb_build_object('type','turnover_task','reservation_id',new.id)
      );
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.guest_confirm_final_order_quote(p_quote_id uuid)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_saved public.reservation_final_quotes%rowtype;
  v_res public.reservations%rowtype;
  v_current jsonb;
  v_services bigint;
  v_owner uuid;
  v_title text;
  v_city text;
  v_payload jsonb;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;

  select * into v_saved
  from public.reservation_final_quotes
  where id=p_quote_id and guest_id=v_uid
  for update;
  if not found or v_saved.status<>'pending_confirmation' then
    raise exception 'Итог уже подтверждён или больше недействителен';
  end if;

  select * into v_res
  from public.reservations
  where id=v_saved.reservation_id and guest_id=v_uid
    and status in ('requested','confirmed')
    and coalesce(payment_status,'pending')<>'paid'
  for update;
  if not found then
    raise exception 'Бронирование закрыто для подтверждения суммы';
  end if;

  v_current:=public.calculate_reservation_customer_quote(v_saved.reservation_id);
  if coalesce((v_current->>'pending_items')::integer,0)>0 then
    update public.reservation_final_quotes set status='expired' where id=p_quote_id;
    raise exception 'Есть пожелания без согласованной цены или решения. Дождитесь ответов и запросите итог заново';
  end if;

  if (v_current->>'total')::bigint<>v_saved.total
    or v_current->'line_items'<>v_saved.customer_line_items then
    update public.reservation_final_quotes set status='expired' where id=p_quote_id;
    raise exception 'Состав или цена заказа изменились. Запросите новый итог и подтвердите его заново';
  end if;

  v_services:=(v_current->>'services_total')::bigint;
  update public.reservations
  set total=(v_current->>'total')::bigint,
      services_total=v_services,
      updated_at=now()
  where id=v_saved.reservation_id and guest_id=v_uid;

  update public.reservation_final_quotes
  set status='confirmed',confirmed_at=now()
  where id=p_quote_id;

  insert into public.reservation_events(reservation_id,actor_id,event_type,message)
  values(
    v_saved.reservation_id,v_uid,'final_order_quote_confirmed',
    'Гость подтвердил единый итог проживания и выбранных услуг перед оплатой'
  );

  -- One complete owner booking notification, created only after explicit guest
  -- confirmation. The owner can now review/confirm the booking and start the
  -- existing 15-minute payment stage.
  select a.owner_id,a.title,a.city into v_owner,v_title,v_city
  from public.apartments a where a.id=v_res.apartment_id;

  v_payload:=jsonb_build_object(
    'type','booking_new',
    'reservation_id',v_res.id,
    'quote_id',p_quote_id,
    'guest_id',v_uid,
    'apartment_title',v_title,
    'city',v_city,
    'check_in',v_res.check_in,
    'check_out',v_res.check_out,
    'guest_count',v_res.guest_count,
    'confirmed_total',(v_current->>'total')::bigint,
    'currency','UZS',
    'line_items',v_current->'line_items'
  );

  perform public.enqueue_owner_notification(
    v_owner,v_res.id,'booking:new:'||v_res.id::text,
    'Подтверждённый заказ гостя',
    'Гость подтвердил единый заказ. Проверьте детали и подтвердите бронирование.',
    now(),v_payload
  );
  perform public.enqueue_owner_notification(
    v_owner,v_res.id,'booking:reminder24:'||v_res.id::text,
    'Подготовка к заезду через сутки',
    'Проверьте квартиру и дополнительные услуги к приезду гостя.',
    v_res.check_in-interval '24 hours',
    jsonb_build_object('type','arrival_reminder','reservation_id',v_res.id)
  );
  perform public.enqueue_owner_notification(
    v_owner,v_res.id,'booking:reminder3:'||v_res.id::text,
    'Скоро заезд',
    'До заезда около трёх часов. Проверьте готовность квартиры.',
    v_res.check_in-interval '3 hours',
    jsonb_build_object('type','arrival_urgent','reservation_id',v_res.id)
  );
  perform public.enqueue_owner_notification(
    v_owner,v_res.id,'booking:checkout2:'||v_res.id::text,
    'Скоро выезд гостя',
    'Подготовьте уборку и смену белья после выезда.',
    v_res.check_out-interval '2 hours',
    jsonb_build_object('type','checkout_reminder','reservation_id',v_res.id)
  );
  perform public.enqueue_owner_notification(
    v_owner,v_res.id,'booking:checkout:'||v_res.id::text,
    'Время выезда',
    'Проверьте выезд гостя и начните уборку квартиры.',
    v_res.check_out,
    jsonb_build_object('type','checkout_due','reservation_id',v_res.id)
  );

  -- Add guest name, product list, services, transfers and guide to the queued
  -- owner messages after the base notifications have been inserted.
  perform public.refresh_owner_booking_prep_notifications(v_res.id);

  return v_current||jsonb_build_object('quote_id',p_quote_id,'status','confirmed');
end;
$$;

revoke all on function public.guest_confirm_final_order_quote(uuid) from public,anon;
grant execute on function public.guest_confirm_final_order_quote(uuid) to authenticated;
