-- Turn on DawaMom emails (approved by Samuel, 12 Dec 2026).
--
-- 1. Appointment emails queued while sending was off (Jul-Nov 2026) are
--    stale: sending them now would tell mothers about long-past visits.
--    Anything queued more than 2 days ago is closed, not sent.
-- 2. Both email workers run every minute. They authenticate with the shared
--    platform worker secret already in Vault (`dawa_mom_worker_secret`, the
--    same one the platform outbox schedule uses).
begin;

update public.appointment_email_outbox
set status = 'permanently_failed',
    last_error = 'expired_before_email_enabled',
    locked_at = null,
    locked_by = null,
    updated_at = now()
where status in ('pending', 'retrying', 'processing')
  and created_at < now() - interval '2 days';

update public.dawa_mom_email_outbox
set status = 'permanently_failed',
    last_error = 'expired_before_email_enabled',
    locked_at = null,
    locked_by = null,
    updated_at = now()
where status in ('pending', 'retrying', 'processing')
  and created_at < now() - interval '2 days';

do $$
declare
  job_id bigint;
  job record;
begin
  if not exists (select 1 from vault.secrets where name = 'dawa_mom_worker_secret') then
    raise exception 'Vault secret dawa_mom_worker_secret is required before scheduling';
  end if;

  for job in
    select * from (values
      ('dawa-mom-transactional-emails-every-minute', 'process-dawa-mom-emails'),
      ('dawa-mom-appointment-emails-every-minute', 'process-appointment-emails')
    ) as j(name, fn)
  loop
    for job_id in select jobid from cron.job where jobname = job.name loop
      perform cron.unschedule(job_id);
    end loop;
    perform cron.schedule(
      job.name,
      '* * * * *',
      format($schedule$
        select net.http_post(
          url := 'https://himbfndvsuwiudtzjojh.supabase.co/functions/v1/%s',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'x-worker-secret', (
              select decrypted_secret from vault.decrypted_secrets
              where name = 'dawa_mom_worker_secret' limit 1
            )
          ),
          body := '{}'::jsonb
        );
      $schedule$, job.fn)
    );
  end loop;
end $$;

commit;
