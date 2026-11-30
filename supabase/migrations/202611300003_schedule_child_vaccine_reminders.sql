-- Daily child vaccine reminders at 06:00 UTC (08:00 Africa/Lusaka).
-- Pure SQL: no HTTP call and no secret, unlike the outbox schedules.

begin;

create extension if not exists pg_cron with schema pg_catalog;

do $$
declare
  existing_job_id bigint;
begin
  for existing_job_id in
    select jobid from cron.job where jobname = 'dawa-mom-child-vaccine-reminders'
  loop
    perform cron.unschedule(existing_job_id);
  end loop;

  perform cron.schedule(
    'dawa-mom-child-vaccine-reminders',
    '0 6 * * *',
    'select public.create_child_vaccine_reminders();'
  );
end $$;

commit;
