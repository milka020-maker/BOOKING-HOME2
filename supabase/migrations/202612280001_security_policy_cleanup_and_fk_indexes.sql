-- BOOKING HOME PREMIUM: remove overlapping owner policies and index remaining foreign keys.
-- Keep owner task visibility restricted to paid, active bookings and preserve RPC-only task writes.

drop policy if exists "owner manages apartment amenities" on public.apartment_amenities;

drop policy if exists "owner role manages apartment photos" on public.apartment_photos;
drop policy if exists "owner role inserts apartment photos" on public.apartment_photos;
drop policy if exists "owner role updates apartment photos" on public.apartment_photos;
drop policy if exists "owner role deletes apartment photos" on public.apartment_photos;

create policy "owner role inserts apartment photos" on public.apartment_photos
  for insert to authenticated with check (
    exists (select 1 from public.apartments a
      where a.id=apartment_id and a.owner_id=(select auth.uid()))
    and exists (select 1 from public.profiles p
      where p.id=(select auth.uid()) and p.role in ('owner','admin'))
  );

create policy "owner role updates apartment photos" on public.apartment_photos
  for update to authenticated using (
    exists (select 1 from public.apartments a
      where a.id=apartment_id and a.owner_id=(select auth.uid()))
    and exists (select 1 from public.profiles p
      where p.id=(select auth.uid()) and p.role in ('owner','admin'))
  ) with check (
    exists (select 1 from public.apartments a
      where a.id=apartment_id and a.owner_id=(select auth.uid()))
    and exists (select 1 from public.profiles p
      where p.id=(select auth.uid()) and p.role in ('owner','admin'))
  );

create policy "owner role deletes apartment photos" on public.apartment_photos
  for delete to authenticated using (
    exists (select 1 from public.apartments a
      where a.id=apartment_id and a.owner_id=(select auth.uid()))
    and exists (select 1 from public.profiles p
      where p.id=(select auth.uid()) and p.role in ('owner','admin'))
  );

drop policy if exists "owner reads tasks for paid stays" on public.reservation_tasks;
drop policy if exists "owner manages tasks for paid stays" on public.reservation_tasks;
drop policy if exists "owner role reads tasks for owned apartments" on public.reservation_tasks;
drop policy if exists "owner role manages tasks for owned apartments" on public.reservation_tasks;

create policy "owner role reads tasks for paid bookings" on public.reservation_tasks
  for select to authenticated using (
    owner_id=(select auth.uid())
    and exists (select 1 from public.profiles p
      where p.id=(select auth.uid()) and p.role in ('owner','admin'))
    and exists (
      select 1 from public.reservations r
      join public.apartments a on a.id=r.apartment_id
      where r.id=reservation_id and a.owner_id=(select auth.uid())
        and r.payment_status='paid'
        and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
    )
  );

revoke insert, update, delete on public.reservation_tasks from anon, authenticated;
grant select on public.reservation_tasks to authenticated;

create or replace function public.owner_complete_reservation_task(p_task_id uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if not exists(select 1 from public.profiles p
    where p.id=auth.uid() and p.role in ('owner','admin')) then
    raise exception 'Owner role required';
  end if;
  update public.reservation_tasks t
  set status='done',completed_at=now()
  where t.id=p_task_id and t.owner_id=auth.uid()
    and t.status in ('pending','in_progress')
    and exists (
      select 1 from public.reservations r
      join public.apartments a on a.id=r.apartment_id
      where r.id=t.reservation_id and a.owner_id=auth.uid()
        and r.payment_status='paid'
        and r.status in ('confirmed','preparing','ready_for_arrival','checked_in','checked_out')
    );
  if not found then raise exception 'Task not found, already completed, or access denied'; end if;
end; $$;
revoke all on function public.owner_complete_reservation_task(uuid) from public;
grant execute on function public.owner_complete_reservation_task(uuid) to authenticated;

-- Cover all remaining foreign keys identified by the Supabase performance advisor.
create index if not exists apartment_reviews_guest_id_idx on public.apartment_reviews(guest_id);
create index if not exists booking_payment_transactions_reservation_id_idx on public.booking_payment_transactions(reservation_id);
create index if not exists market_listing_sources_apartment_id_idx on public.market_listing_sources(apartment_id);
create index if not exists market_price_observations_source_id_idx on public.market_price_observations(source_id);
create index if not exists owner_booking_notification_outbox_owner_id_idx on public.owner_booking_notification_outbox(owner_id);
create index if not exists reservation_conversations_guest_id_idx on public.reservation_conversations(guest_id);
create index if not exists reservation_conversations_owner_id_idx on public.reservation_conversations(owner_id);
create index if not exists reservation_events_actor_id_idx on public.reservation_events(actor_id);
create index if not exists reservation_messages_sender_id_idx on public.reservation_messages(sender_id);
create index if not exists reservation_services_reservation_id_idx on public.reservation_services(reservation_id);
create index if not exists reservation_services_service_id_idx on public.reservation_services(service_id);
create index if not exists reservation_tasks_reservation_id_idx on public.reservation_tasks(reservation_id);
create index if not exists service_catalog_owner_id_idx on public.service_catalog(owner_id);
create index if not exists shopping_agent_runs_guest_id_idx on public.shopping_agent_runs(guest_id);
