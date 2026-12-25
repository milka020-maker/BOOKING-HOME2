-- Create persistent owner preparation/transport tasks when a reservation is confirmed.
create or replace function public.create_owner_tasks_for_confirmed_reservation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_id uuid;
  v_note text;
begin
  if new.status = 'confirmed' and old.status is distinct from 'confirmed' then
    select a.owner_id into v_owner_id
    from public.apartments a
    where a.id = new.apartment_id;

    if v_owner_id is null then
      raise exception 'Reservation owner not found';
    end if;

    insert into public.reservation_tasks(
      reservation_id, owner_id, title, details, due_at
    ) values (
      new.id, v_owner_id, 'Подготовить апартаменты',
      'Проверить уборку, бельё, доступ и готовность квартиры к заезду.',
      new.check_in - interval '3 hours'
    );

    insert into public.reservation_tasks(
      reservation_id, owner_id, title, details, due_at
    ) values (
      new.id, v_owner_id, 'Подготовить выезд и уборку',
      'Согласовать выезд, проверить квартиру и организовать уборку после проживания.',
      new.check_out
    );

    v_note := lower(coalesce(new.guest_note, ''));
    if position('трансфер' in v_note) > 0 or position('водитель' in v_note) > 0 then
      insert into public.reservation_tasks(
        reservation_id, owner_id, title, details, due_at
      ) values (
        new.id, v_owner_id, 'Подтвердить транспорт',
        'Связаться с гостем и подтвердить место встречи, время и обратный маршрут.',
        new.check_in - interval '2 hours'
      );
    end if;

    if position('гид' in v_note) > 0 then
      insert into public.reservation_tasks(
        reservation_id, owner_id, title, details, due_at
      ) values (
        new.id, v_owner_id, 'Согласовать гида',
        'Подтвердить пожелания гостя и доступность гида.',
        new.check_in - interval '1 day'
      );
    end if;

    if position('продукт' in v_note) > 0 then
      insert into public.reservation_tasks(
        reservation_id, owner_id, title, details, due_at
      ) values (
        new.id, v_owner_id, 'Подготовить заказ продуктов',
        'Проверить список продуктов и согласовать итоговую стоимость с гостем.',
        new.check_in - interval '4 hours'
      );
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.create_owner_tasks_for_confirmed_reservation() from public, anon, authenticated;

drop trigger if exists reservations_create_owner_tasks on public.reservations;
create trigger reservations_create_owner_tasks
after update of status on public.reservations
for each row
execute function public.create_owner_tasks_for_confirmed_reservation();

create or replace function public.owner_complete_reservation_task(p_task_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  update public.reservation_tasks t
  set status = 'done',
      completed_at = now()
  where t.id = p_task_id
    and t.owner_id = auth.uid()
    and exists (
      select 1
      from public.reservations r
      join public.apartments a on a.id = r.apartment_id
      where r.id = t.reservation_id and a.owner_id = auth.uid()
    )
    and t.status in ('pending', 'in_progress');

  if not found then
    raise exception 'Task not found, already completed, or access denied';
  end if;
end;
$$;

revoke all on function public.owner_complete_reservation_task(uuid) from public;
grant execute on function public.owner_complete_reservation_task(uuid) to authenticated;

comment on function public.create_owner_tasks_for_confirmed_reservation() is
  'Creates owner preparation, checkout/cleaning and request-specific tasks on first reservation confirmation.';
