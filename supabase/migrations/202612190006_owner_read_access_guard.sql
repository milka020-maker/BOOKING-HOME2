-- Booking Home: enforce owner role on owner-side read access as well as writes.

drop policy if exists "guest or owner reads reservations" on public.reservations;
create policy "guest or owner reads reservations"
  on public.reservations for select to authenticated
  using (
    guest_id = auth.uid()
    or exists (
      select 1 from public.apartments a
      where a.id = apartment_id
        and a.owner_id = auth.uid()
        and public.has_booking_home_owner_role(auth.uid())
    )
  );

drop policy if exists "reservation service read guest owner" on public.reservation_services;
create policy "reservation service read guest owner"
  on public.reservation_services for select to authenticated
  using (exists (
    select 1
    from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = reservation_id
      and (
        r.guest_id = auth.uid()
        or (a.owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
      )
  ));

drop policy if exists "owner reads tasks" on public.reservation_tasks;
create policy "owner reads tasks"
  on public.reservation_tasks for select to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));

drop policy if exists "guest owner read events" on public.reservation_events;
create policy "guest owner read events"
  on public.reservation_events for select to authenticated
  using (exists (
    select 1
    from public.reservations r
    join public.apartments a on a.id = r.apartment_id
    where r.id = reservation_id
      and (
        r.guest_id = auth.uid()
        or (a.owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()))
      )
  ));

drop policy if exists "owners read own notifications" on public.owner_notifications;
create policy "owners read own notifications"
  on public.owner_notifications for select to authenticated
  using (owner_id = auth.uid() and public.has_booking_home_owner_role(auth.uid()));
