-- BOOKING HOME PREMIUM — require owner/admin role for owner-side booking, event and chat visibility.
-- Guest access remains limited to the guest's own reservation and linked event/chat rows.

begin;

drop policy if exists "guest reads own and owner reads paid booking events" on public.reservation_events;
create policy "guest reads own and owner role reads paid booking events" on public.reservation_events
for select to authenticated using (
  exists (
    select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
    where r.id=reservation_events.reservation_id and (
      r.guest_id=auth.uid() or (
        r.payment_status='paid' and a.owner_id=auth.uid()
        and exists (select 1 from public.profiles p where p.id=auth.uid()
          and p.role in ('owner'::public.account_role,'admin'::public.account_role))
      )
    )
  )
);

drop policy if exists "participants read paid booking conversations" on public.reservation_conversations;
create policy "participants read paid booking conversations" on public.reservation_conversations
for select to authenticated using (
  exists (
    select 1 from public.reservations r join public.apartments a on a.id=r.apartment_id
    where r.id=reservation_conversations.reservation_id and r.payment_status='paid'
      and (r.guest_id=auth.uid() or (
        a.owner_id=auth.uid()
        and exists (select 1 from public.profiles p where p.id=auth.uid()
          and p.role in ('owner'::public.account_role,'admin'::public.account_role))
      ))
  )
);

drop policy if exists "participants read paid booking messages" on public.reservation_messages;
create policy "participants read paid booking messages" on public.reservation_messages
for select to authenticated using (
  exists (
    select 1 from public.reservation_conversations c
    join public.reservations r on r.id=c.reservation_id
    join public.apartments a on a.id=r.apartment_id
    where c.id=reservation_messages.conversation_id and r.payment_status='paid'
      and (r.guest_id=auth.uid() or (
        a.owner_id=auth.uid()
        and exists (select 1 from public.profiles p where p.id=auth.uid()
          and p.role in ('owner'::public.account_role,'admin'::public.account_role))
      ))
  )
);

drop policy if exists "guest reads own and owner role reads paid confirmed bookings" on public.reservations;
create policy "guest reads own and owner role reads paid confirmed bookings" on public.reservations
for select to authenticated using (
  guest_id=auth.uid() or (
    payment_status='paid'
    and status in ('confirmed'::public.reservation_status,'preparing'::public.reservation_status,
      'ready_for_arrival'::public.reservation_status,'checked_in'::public.reservation_status,
      'checked_out'::public.reservation_status)
    and exists (select 1 from public.apartments a where a.id=reservations.apartment_id and a.owner_id=auth.uid())
    and exists (select 1 from public.profiles p where p.id=auth.uid()
      and p.role in ('owner'::public.account_role,'admin'::public.account_role))
  )
);

commit;
