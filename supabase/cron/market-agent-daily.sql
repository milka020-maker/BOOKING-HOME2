-- Run through psql with -v project_url=... -v market_agent_cron_secret=... (the deploy workflow does this).
-- For manual SQL Editor use, create both Vault secrets first and omit the two psql-variable SELECT statements below.
-- Daily at 01:00 UTC (06:00 Uzbekistan time).
create extension if not exists supabase_vault with schema vault;
select vault.create_secret(:'project_url','project_url')
where not exists(select 1 from vault.secrets where name='project_url');
select vault.create_secret(:'market_agent_cron_secret','market_agent_cron_secret')
where not exists(select 1 from vault.secrets where name='market_agent_cron_secret');

create extension if not exists pg_cron;
create extension if not exists pg_net;
select cron.unschedule('booking-home-market-agent-daily')
where exists (select 1 from cron.job where jobname='booking-home-market-agent-daily');
select cron.schedule(
  'booking-home-market-agent-daily',
  '0 1 * * *',
  $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name='project_url') || '/functions/v1/market-agent',
    headers := jsonb_build_object(
      'Content-Type','application/json',
      'x-market-agent-cron-secret',(select decrypted_secret from vault.decrypted_secrets where name='market_agent_cron_secret')
    ),
    body := jsonb_build_object('city','')
  );
  $$
);

-- To rotate either Vault secret, remove the existing row from vault.secrets and rerun this file.
