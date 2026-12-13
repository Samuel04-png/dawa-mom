-- Switch confidential follow-up on (13 Dec 2026, Dr Kalisto approved).
-- Mothers see the screens only in an app build made with
-- --dart-define=DAWA_CONFIDENTIAL_FOLLOWUP_ENABLED=true.
update public.app_feature_flags
set enabled = true, updated_at = now()
where key = 'confidential_followup';
