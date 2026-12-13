-- Run after 202612120002 on a disposable/local database. Rolled back.
begin;
do $$
declare n int;
begin
  select count(*) into n
  from information_schema.role_table_grants
  where grantee = 'anon' and table_schema = 'public';
  if n > 0 then raise exception 'anon still has % table grants in public', n; end if;

  select count(*) into n from pg_policies
  where schemaname = 'public' and tablename in ('conversations','orders','user_states');
  if n > 0 then raise exception 'conversations/orders/user_states still have % policies', n; end if;

  if to_regclass('public.conversations') is not null
     and has_table_privilege('authenticated', 'public.conversations', 'select') then
    raise exception 'authenticated can still read conversations';
  end if;
  if not has_table_privilege('authenticated', 'public.mothers', 'select') then
    raise exception 'signed-in mothers lost access to mothers';
  end if;
  if to_regclass('public.conversations') is not null
     and not has_table_privilege('service_role', 'public.conversations', 'select') then
    raise exception 'service role lost access to conversations';
  end if;
end $$;

set local role anon;
do $$
begin
  perform 1 from public.mothers limit 1;
  raise exception 'anon could query mothers';
exception when insufficient_privilege then null;
end $$;
reset role;
select 'revoke_anon_table_access: ok';
rollback;
