# Confidential follow-up in DawaMom (HIV). Built 12-13 Dec 2026, OFF, NOT deployed

Two switches, both off: the build flag `DAWA_CONFIDENTIAL_FOLLOWUP_ENABLED`
and the server flag `app_feature_flags('confidential_followup')`. With the
build flag off the app makes no request for this at all.

## What the mother sees (only when both are on)
- Profile > Settings: a neutral row, "Private health details (Optional)".
  Inside, she can add "I am living with HIV" or "I am HIV-negative", change
  it, or remove it. She is never prompted, and nothing is pre-selected.
  This is the only screen that uses the word HIV, and only after she opens it.
- Care tab: a "Your follow-up care" card, ONLY if she said positive, her
  clinic has her in follow-up, or a baby is in follow-up. It uses neutral
  wording only ("Mwila's 6-week test visit", "Helpful reminders").
- Everyone else sees nothing anywhere. Nothing appears on Home, and nothing
  is sent as a notification, SMS or email.
- Nothing is cached on the phone.

## Data
- `mother_private_health`: her answer. RLS: only she can read or write it.
- `confidential_followup`: written only by the server from Clinician; she
  can read her own rows.
- Her change queues `confidential_followup.self_report` with only her
  mother id. The sender reads her current answer at delivery time.

## Switching it on (needs Samuel's OK; Clinician side in its own doc)
1. `supabase db push --linked` (202612120004)
2. `supabase functions deploy receive-dawa-clinician-followup --no-verify-jwt --project-ref himbfndvsuwiudtzjojh`
   and redeploy `process-dawa-platform-outbox`
3. `supabase secrets set DAWA_CLINICIAN_FOLLOWUP_URL=https://eatliepvwrviogsnqavu.supabase.co/functions/v1/sync-dawa-mom-followup --project-ref himbfndvsuwiudtzjojh`
4. Flag on: `update app_feature_flags set enabled = true where key = 'confidential_followup';`
5. Build the app with `--dart-define=DAWA_CONFIDENTIAL_FOLLOWUP_ENABLED=true`.

## Tests
- `test/confidential_followup_test.dart` (9), including "never says HIV
  outside the private page" and "no request while off".
- `supabase/functions/receive-dawa-clinician-followup/index_test.ts` (3).
- `supabase/tests/confidential_followup.sql`: own-only access, no app
  writes to clinic state, nothing queued while off, minimal payload,
  idempotent and order-safe receiver. **Not run yet** (local Docker was down).

## Switched on 13 Dec 2026
Applied 202612120004 and 202612130001; server flag ON; receiver and outbox
deployed; DAWA_CLINICIAN_FOLLOWUP_URL set. Mothers see the screens only in a
build made with --dart-define=DAWA_CONFIDENTIAL_FOLLOWUP_ENABLED=true.
