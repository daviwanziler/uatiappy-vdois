-- Privilege regression tests for the UatiAppy public schema.
-- Run only against a disposable local/test Supabase database.
begin;

create extension if not exists pgtap with schema extensions;
select extensions.plan(36);

-- anon must have no direct table privileges on the four API-facing MVP tables.
select extensions.ok(not has_table_privilege('anon', 'public.employee_profiles', 'SELECT'), 'anon cannot select employee profiles');
select extensions.ok(not has_table_privilege('anon', 'public.conversations', 'SELECT'), 'anon cannot select conversations');
select extensions.ok(not has_table_privilege('anon', 'public.conversation_participants', 'SELECT'), 'anon cannot select participants');
select extensions.ok(not has_table_privilege('anon', 'public.messages', 'SELECT'), 'anon cannot select messages');

select extensions.ok(not has_table_privilege('anon', 'public.employee_profiles', 'INSERT'), 'anon cannot insert employee profiles');
select extensions.ok(not has_table_privilege('anon', 'public.conversations', 'INSERT'), 'anon cannot insert conversations');
select extensions.ok(not has_table_privilege('anon', 'public.conversation_participants', 'INSERT'), 'anon cannot insert participants');
select extensions.ok(not has_table_privilege('anon', 'public.messages', 'INSERT'), 'anon cannot insert messages');

select extensions.ok(not has_table_privilege('anon', 'public.employee_profiles', 'TRUNCATE'), 'anon cannot truncate employee profiles');
select extensions.ok(not has_table_privilege('anon', 'public.conversations', 'TRUNCATE'), 'anon cannot truncate conversations');
select extensions.ok(not has_table_privilege('anon', 'public.conversation_participants', 'TRUNCATE'), 'anon cannot truncate participants');
select extensions.ok(not has_table_privilege('anon', 'public.messages', 'TRUNCATE'), 'anon cannot truncate messages');

-- authenticated can read through RLS, but cannot bypass policies with
-- maintenance, update, delete, or arbitrary inserts.
select extensions.ok(not has_table_privilege('authenticated', 'public.employee_profiles', 'TRUNCATE'), 'authenticated cannot truncate employee profiles');
select extensions.ok(not has_table_privilege('authenticated', 'public.conversations', 'TRUNCATE'), 'authenticated cannot truncate conversations');
select extensions.ok(not has_table_privilege('authenticated', 'public.conversation_participants', 'TRUNCATE'), 'authenticated cannot truncate participants');
select extensions.ok(not has_table_privilege('authenticated', 'public.messages', 'TRUNCATE'), 'authenticated cannot truncate messages');

select extensions.ok(not has_table_privilege('authenticated', 'public.employee_profiles', 'UPDATE'), 'authenticated cannot update employee profiles directly');
select extensions.ok(not has_table_privilege('authenticated', 'public.employee_profiles', 'DELETE'), 'authenticated cannot delete employee profiles directly');
select extensions.ok(not has_table_privilege('authenticated', 'public.conversations', 'UPDATE'), 'authenticated cannot update conversations directly');
select extensions.ok(not has_table_privilege('authenticated', 'public.conversations', 'DELETE'), 'authenticated cannot delete conversations directly');

select extensions.ok(has_table_privilege('authenticated', 'public.employee_profiles', 'SELECT'), 'authenticated can select employee profiles through RLS');
select extensions.ok(has_table_privilege('authenticated', 'public.conversations', 'SELECT'), 'authenticated can select conversations through RLS');
select extensions.ok(has_table_privilege('authenticated', 'public.conversation_participants', 'SELECT'), 'authenticated can select participants through RLS');
select extensions.ok(has_table_privilege('authenticated', 'public.messages', 'SELECT'), 'authenticated can select messages through RLS');
select extensions.ok(has_table_privilege('authenticated', 'public.messages', 'INSERT'), 'authenticated can attempt message inserts subject to RLS');

select extensions.ok(not has_table_privilege('authenticated', 'public.conversations', 'INSERT'), 'authenticated cannot create conversations by direct insert');
select extensions.ok(not has_table_privilege('authenticated', 'public.conversation_participants', 'INSERT'), 'authenticated cannot add participants by direct insert');
select extensions.ok(not has_table_privilege('authenticated', 'public.employee_profiles', 'INSERT'), 'authenticated cannot provision profiles by direct insert');

select extensions.ok(not has_function_privilege('anon', 'public.is_active_employee()', 'EXECUTE'), 'anon cannot execute employee helper');
select extensions.ok(not has_function_privilege('anon', 'public.create_direct_conversation(uuid)', 'EXECUTE'), 'anon cannot execute conversation RPC');
select extensions.ok(has_function_privilege('authenticated', 'public.is_active_employee()', 'EXECUTE'), 'authenticated can execute RLS helper');
select extensions.ok(has_function_privilege('authenticated', 'public.create_direct_conversation(uuid)', 'EXECUTE'), 'authenticated can execute validated conversation RPC');
select extensions.ok(not has_function_privilege('authenticated', 'public.cleanup_employee_creation_audit()', 'EXECUTE'), 'authenticated cannot execute audit cleanup');

-- No owner-specific defaults may grant API roles privileges on future objects.
select extensions.is((
  select count(*)::integer
  from pg_default_acl d
  cross join lateral aclexplode(d.defaclacl) a
  join pg_roles owner_role on owner_role.oid = d.defaclrole
  where d.defaclnamespace = 'public'::regnamespace
    and d.defaclobjtype = 'r'
    and owner_role.rolname in ('postgres', 'supabase_admin')
    and a.grantee in (select oid from pg_roles where rolname in ('anon', 'authenticated'))
), 0, 'future public tables have no anon/authenticated default grants');

select extensions.is((
  select count(*)::integer
  from pg_default_acl d
  cross join lateral aclexplode(d.defaclacl) a
  join pg_roles owner_role on owner_role.oid = d.defaclrole
  where d.defaclnamespace = 'public'::regnamespace
    and d.defaclobjtype = 'S'
    and owner_role.rolname in ('postgres', 'supabase_admin')
    and a.grantee in (select oid from pg_roles where rolname in ('anon', 'authenticated'))
), 0, 'future public sequences have no anon/authenticated default grants');

select extensions.is((
  select count(*)::integer
  from pg_default_acl d
  cross join lateral aclexplode(d.defaclacl) a
  join pg_roles owner_role on owner_role.oid = d.defaclrole
  where d.defaclnamespace = 'public'::regnamespace
    and d.defaclobjtype = 'f'
    and owner_role.rolname in ('postgres', 'supabase_admin')
    and a.grantee in (
      0,
      (select oid from pg_roles where rolname = 'anon'),
      (select oid from pg_roles where rolname = 'authenticated')
    )
), 0, 'future public functions have no PUBLIC/anon/authenticated default grants');

select * from extensions.finish();
rollback;
