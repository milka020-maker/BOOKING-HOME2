-- Private diagnostic report journal with server-controlled email delivery state.
create table if not exists public.diagnostic_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  user_role public.account_role not null,
  session_id text not null check (length(session_id) between 1 and 120),
  device_context jsonb not null default '{}'::jsonb,
  report_text text not null check (length(report_text) between 1 and 100000),
  delivery_status text not null default 'queued'
    check (delivery_status in ('queued','sent','failed')),
  provider_message_id text,
  error_summary text,
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index if not exists diagnostic_reports_user_created_idx
  on public.diagnostic_reports(user_id,created_at desc);
alter table public.diagnostic_reports enable row level security;
drop policy if exists "users read own diagnostic reports" on public.diagnostic_reports;
create policy "users read own diagnostic reports" on public.diagnostic_reports
for select to authenticated
using (user_id=auth.uid() or public.is_current_user_admin());
revoke all on public.diagnostic_reports from anon,authenticated;
grant select on public.diagnostic_reports to authenticated;
grant all on public.diagnostic_reports to service_role;
comment on table public.diagnostic_reports is
  'Private diagnostic reports. Only the owning user/admin may read; Edge Function service role writes delivery records.';
