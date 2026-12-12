# Turning on DawaMom emails (checked 12 Dec 2026)

Two workers send email through Resend. Both are deployed and ACTIVE, but
nothing calls them on a schedule, and the voucher/welcome worker is missing
its secrets.

| Worker | Sends | Secrets present | Missing |
|---|---|---|---|
| `process-appointment-emails` | appointment booked/confirmed/cancelled | `RESEND_API_KEY`, `APPOINTMENT_EMAIL_FROM`, `APPOINTMENT_EMAIL_WORKER_SECRET` (set Jul 2026) | a schedule |
| `process-dawa-mom-emails` | welcome, reward unlocked, voucher claimed | `RESEND_API_KEY` | `DAWA_MOM_EMAIL_FROM`, `DAWA_MOM_EMAIL_WORKER_SECRET`, JWT check off, a schedule |

Optional: `DAWA_CLINICIAN_EMAIL_RESOLVER_URL` and `_TOKEN` let appointment
emails also reach clinicians.

## What Samuel needs to provide
1. In Resend (resend.com → Domains), confirm the sending domain (for example
   dawa-health.com) shows **Verified**, then choose the From address.
2. Check that the `RESEND_API_KEY` already set in July is still active in
   Resend → API Keys. If not, create a new key.

## Commands (run from the dawa-mom folder)
```bash
supabase secrets set DAWA_MOM_EMAIL_FROM="DawaMom <hello@YOUR-VERIFIED-DOMAIN>" --project-ref himbfndvsuwiudtzjojh
supabase secrets set DAWA_MOM_EMAIL_WORKER_SECRET="$(openssl rand -hex 32)" --project-ref himbfndvsuwiudtzjojh
supabase functions deploy process-dawa-mom-emails --no-verify-jwt --project-ref himbfndvsuwiudtzjojh
```
Only if the Resend key needs replacing:
```bash
supabase secrets set RESEND_API_KEY="re_..." --project-ref himbfndvsuwiudtzjojh
```

## Schedule (needed for any email to go out)
Each worker only sends when it's called with its secret in the
`x-worker-secret` header. Store both secrets in Vault and schedule them every
minute in the SQL editor. Use the same values you set above; the
appointment secret's value can't be read back from Supabase, so if it's
unknown, set a new one with `supabase secrets set` and use that.
```sql
select vault.create_secret('<DAWA_MOM_EMAIL_WORKER_SECRET>', 'dawa_mom_email_worker_secret');
select vault.create_secret('<APPOINTMENT_EMAIL_WORKER_SECRET>', 'dawa_mom_appointment_email_worker_secret');

select cron.schedule('dawa-mom-emails-every-minute', '* * * * *', $$
  select net.http_post(
    url := 'https://himbfndvsuwiudtzjojh.supabase.co/functions/v1/process-dawa-mom-emails',
    headers := jsonb_build_object('Content-Type','application/json','x-worker-secret',
      (select decrypted_secret from vault.decrypted_secrets where name = 'dawa_mom_email_worker_secret')),
    body := '{}'::jsonb);
$$);
select cron.schedule('dawa-mom-appointment-emails-every-minute', '* * * * *', $$
  select net.http_post(
    url := 'https://himbfndvsuwiudtzjojh.supabase.co/functions/v1/process-appointment-emails',
    headers := jsonb_build_object('Content-Type','application/json','x-worker-secret',
      (select decrypted_secret from vault.decrypted_secrets where name = 'dawa_mom_appointment_email_worker_secret')),
    body := '{}'::jsonb);
$$);
```
I can turn the schedule into a reviewed migration once the secrets are set.

## Test
Book an appointment with a test mother account whose email you can read.
Within about a minute, an email should arrive.
