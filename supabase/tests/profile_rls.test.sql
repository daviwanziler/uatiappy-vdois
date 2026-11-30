-- Run with: supabase test db
-- Profile authorization contract: employees read only themselves;
-- active administrators may read profiles; anon has no table privilege.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(10);

\set employee_a '11111111-1111-4111-8111-111111111111'
\set employee_b '22222222-2222-4222-8222-222222222222'
\set active_admin '33333333-3333-4333-8333-333333333333'
\set inactive_admin '44444444-4444-4444-8444-444444444444'
\set missing_profile '55555555-5555-4555-8555-555555555555'

insert into auth.users(
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  (:'employee_a', 'authenticated', 'authenticated', 'employee-a@profile-rls.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true}', '{}', now(), now()),
  (:'employee_b', 'authenticated', 'authenticated', 'employee-b@profile-rls.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true}', '{}', now(), now()),
  (:'active_admin', 'authenticated', 'authenticated', 'active-admin@profile-rls.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"ADMINISTRADOR","provisioned_by_admin":true}', '{}', now(), now()),
  (:'inactive_admin', 'authenticated', 'authenticated', 'inactive-admin@profile-rls.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"ADMINISTRADOR","provisioned_by_admin":true}', '{}', now(), now()),
  (:'missing_profile', 'authenticated', 'authenticated', 'missing@profile-rls.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true}', '{}', now(), now());

update public.employee_profiles
set account_status = 'BLOCKED'
where user_id = :'inactive_admin';

delete from public.employee_profiles
where user_id = :'missing_profile';

select extensions.ok(
  (select relrowsecurity from pg_class where oid = 'public.employee_profiles'::regclass),
  'RLS is enabled on employee_profiles'
);
select extensions.ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'employee_profiles'
      and policyname = 'employee_profiles_read_self_or_admin'
      and cmd = 'SELECT'
      and roles @> array['authenticated']::name[]
  ),
  'self-or-active-admin SELECT policy is installed for authenticated'
);
select extensions.ok(
  has_table_privilege('authenticated', 'public.employee_profiles', 'SELECT'),
  'authenticated role can issue profile SELECT subject to RLS'
);
select extensions.ok(
  not has_table_privilege('anon', 'public.employee_profiles', 'SELECT'),
  'anon role has no SELECT table privilege on employee_profiles'
);

select set_config('request.jwt.claim.sub', :'employee_a', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', :'employee_a', 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'FUNCIONARIO')
)::text, true);
set local role authenticated;
select extensions.is(
  (select count(*)::int from public.employee_profiles where user_id = :'employee_a'),
  1,
  'employee A can read their own profile'
);
select extensions.is(
  (select count(*)::int from public.employee_profiles where user_id = :'employee_b'),
  0,
  'employee A cannot read employee B profile'
);
reset role;

select set_config('request.jwt.claim.sub', :'employee_b', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', :'employee_b', 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'FUNCIONARIO')
)::text, true);
set local role authenticated;
select extensions.is(
  (select count(*)::int from public.employee_profiles where user_id = :'employee_b'),
  1,
  'employee B can read their own profile'
);
reset role;

select set_config('request.jwt.claim.sub', :'active_admin', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', :'active_admin', 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'ADMINISTRADOR')
)::text, true);
set local role authenticated;
select extensions.is(
  (select count(*)::int from public.employee_profiles),
  4,
  'active administrator can read own profile and other existing profiles'
);
reset role;

select set_config('request.jwt.claim.sub', :'inactive_admin', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', :'inactive_admin', 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'ADMINISTRADOR')
)::text, true);
set local role authenticated;
select extensions.is(
  (select count(*)::int from public.employee_profiles where user_id = :'employee_b'),
  0,
  'inactive administrator cannot read another employee profile'
);
reset role;

select set_config('request.jwt.claim.sub', :'missing_profile', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', :'missing_profile', 'role', 'authenticated',
  'app_metadata', jsonb_build_object('role', 'FUNCIONARIO')
)::text, true);
set local role authenticated;
select extensions.is(
  (select count(*)::int from public.employee_profiles where user_id = :'missing_profile'),
  0,
  'authenticated account without a profile receives no profile row'
);
reset role;

set local role anon;
select extensions.throws_ok(
  $$select * from public.employee_profiles$$,
  '42501',
  null,
  'unauthenticated anon role cannot query employee profiles'
);
reset role;

select * from extensions.finish();
rollback;
