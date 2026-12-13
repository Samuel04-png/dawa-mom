-- Security tidy-up (approved by Samuel, 12 Dec 2026).
--
-- 1. Signed-out (anon) callers lose all table privileges in public. Every
--    table already had RLS on with no anon policy, so anon saw no rows; this
--    removes the leftover grants so a future policy slip cannot expose data.
--    The app, the Edge Functions (user JWT or service role) and the
--    Clinician sync (service role) never touch tables as anon.
-- 2. conversations, orders and user_states had an "Allow all" policy with no
--    role, so anyone holding the public key could read and change them.
--    conversations holds WhatsApp phone numbers and messages (last written
--    May 2026). Only the service role (which bypasses RLS) may use them now.
--
-- Rollback: re-grant only what a reviewed feature needs; never restore
-- "Allow all".
begin;

revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
alter default privileges for role postgres in schema public
  revoke all on tables from anon;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon;

-- These three tables were created outside migrations, so guard by name.
do $$
declare t text;
begin
  foreach t in array array['conversations', 'orders', 'user_states'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop policy if exists "Allow all" on public.%I', t);
      execute format('revoke all on table public.%I from authenticated', t);
    end if;
  end loop;
end $$;

commit;
