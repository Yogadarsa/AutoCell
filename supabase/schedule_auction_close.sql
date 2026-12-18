-- Run as the database owner after enabling pg_cron in Supabase Database >
-- Extensions. This schedules authoritative closure even with no app open.
create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;
select cron.schedule(
  'auto-cell-close-auctions',
  '* * * * *',
  'select public.settle_expired_auctions();'
);
