-- Tests for the one-time initial administrator bootstrap state machine.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(20);

\set bootstrap_user '77777777-7777-4777-8777-777777777777'

select extensions.ok(
  not has_table_privilege('anon', 'public.initial_admin_bootstrap_state', 'SELECT'),
  'anon cannot read the bootstrap state table directly'
);
select extensions.ok(
  not has_table_privilege('authenticated', 'public.initial_admin_bootstrap_state', 'SELECT'),
  'authenticated cannot read the bootstrap state table directly'
);
select extensions.ok(
  not has_function_privilege('anon', 'public.claim_initial_admin_bootstrap(text)', 'EXECUTE'),
  'anon cannot claim the bootstrap reservation'
);
select extensions.ok(
  not has_function_privilege('authenticated', 'public.complete_initial_admin_bootstrap(uuid, uuid)', 'EXECUTE'),
  'authenticated cannot complete the bootstrap directly'
);
select extensions.ok(
  has_function_privilege('service_role', 'public.claim_initial_admin_bootstrap(text)', 'EXECUTE'),
  'service role can claim the bootstrap reservation'
);
select extensions.ok(
  has_function_privilege('service_role', 'public.complete_initial_admin_bootstrap(uuid, uuid)', 'EXECUTE'),
  'service role can finalize the bootstrap'
);
select extensions.ok(
  has_function_privilege('service_role', 'public.release_initial_admin_bootstrap(uuid)', 'EXECUTE'),
  'service role can release a failed bootstrap reservation'
);

select extensions.is(
  (select count(*)::integer from public.initial_admin_bootstrap_state),
  1,
  'the bootstrap state table maintains exactly one singleton row'
);

select extensions.is(
  (select status from public.initial_admin_bootstrap_state where singleton = true),
  'NOT_STARTED',
  'bootstrap begins in the NOT_STARTED state'
);

select extensions.throws_ok(
  'select * from public.claim_initial_admin_bootstrap(''not-an-email'')',
  '22023',
  'E-mail inválido.',
  'bootstrap rejects malformed email before reserving the state'
);

select attempt_id as bootstrap_attempt_id
from public.claim_initial_admin_bootstrap('bootstrap-admin@uatiappy.test')
where claimed
\gset

select extensions.ok(
  length(:'bootstrap_attempt_id') > 0,
  'first valid request receives a unique bootstrap attempt'
);

select extensions.is(
  (select claimed from public.claim_initial_admin_bootstrap('bootstrap-admin@uatiappy.test')),
  false,
  'a concurrent request cannot claim an active bootstrap lease'
);

insert into auth.users(
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values (
  :'bootstrap_user', 'authenticated', 'authenticated', 'bootstrap-admin@uatiappy.test', '', now(),
  jsonb_build_object(
    'provider', 'email',
    'providers', jsonb_build_array('email'),
    'role', 'ADMINISTRADOR',
    'provisioned_by_admin', true,
    'initial_admin_bootstrap_attempt_id', :'bootstrap_attempt_id'
  ),
  '{}', now(), now()
);

select extensions.throws_ok(
  format(
    'select public.complete_initial_admin_bootstrap(%L::uuid, %L::uuid)',
    '88888888-8888-4888-8888-888888888888',
    :'bootstrap_user'
  ),
  '42501',
  'Tentativa de bootstrap inválida.',
  'bootstrap rejects a completion request with an unrelated attempt UUID'
);

select extensions.throws_ok(
  format(
    'select public.complete_initial_admin_bootstrap(%L::uuid, %L::uuid)',
    :'bootstrap_attempt_id',
    '88888888-8888-4888-8888-888888888888'
  ),
  '42501',
  'Conta Auth não corresponde à tentativa de bootstrap.',
  'bootstrap rejects a different Auth user even when the attempt UUID is correct'
);

select extensions.ok(
  public.complete_initial_admin_bootstrap(:'bootstrap_attempt_id'::uuid, :'bootstrap_user'::uuid),
  'only the Auth user correlated to the claimed attempt can complete bootstrap'
);

select extensions.is(
  (select role from public.employee_profiles where user_id = :'bootstrap_user'::uuid),
  'ADMINISTRADOR',
  'Auth metadata provisions the administrator role'
);

select extensions.is(
  (select account_status from public.employee_profiles where user_id = :'bootstrap_user'::uuid),
  'ACTIVE',
  'trusted server-side provisioning activates the first administrator'
);

select extensions.is(
  (select status from public.initial_admin_bootstrap_state where singleton = true),
  'COMPLETED',
  'successful completion permanently closes bootstrap'
);

select extensions.is(
  (select claimed from public.claim_initial_admin_bootstrap('bootstrap-admin@uatiappy.test')),
  false,
  'bootstrap cannot be claimed again after completion'
);

select extensions.is(
  public.release_initial_admin_bootstrap(:'bootstrap_attempt_id'::uuid),
  false,
  'completed bootstrap cannot be released or reset'
);

select * from extensions.finish();
rollback;
