-- Regression tests for SQA findings #122 and #123, plus audit-history preservation.
-- Run with: supabase test db. This file runs inside a rollback-only transaction.
begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(16);

\set audit_actor '11111111-1111-4111-8111-111111111111'
\set duplicate_user '22222222-2222-4222-8222-222222222222'
\set recovery_user '33333333-3333-4333-8333-333333333333'
\set record_user '44444444-4444-4444-8444-444444444444'
\set cleanup_user '55555555-5555-4555-8555-555555555555'
\set duplicate_attempt 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
\set recovery_attempt 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1'
\set recovery_retry 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1'
\set record_attempt 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1'
\set cleanup_recovery_attempt 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1'
\set cleanup_timeout_attempt 'ffffffff-ffff-4fff-8fff-fffffffffff1'

insert into auth.users(
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
  (:'audit_actor', 'authenticated', 'authenticated', 'sqa-actor@uatiappy.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO"}', '{}', now(), now()),
  (:'duplicate_user', 'authenticated', 'authenticated', 'sqa-duplicate@uatiappy.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true}', '{}', now(), now()),
  (:'recovery_user', 'authenticated', 'authenticated', 'sqa-recovery@uatiappy.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true,"employee_creation_attempt_id":"bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1"}', '{}', now(), now()),
  (:'record_user', 'authenticated', 'authenticated', 'sqa-record@uatiappy.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true,"employee_creation_attempt_id":"dddddddd-dddd-4ddd-8ddd-ddddddddddd1"}', '{}', now(), now()),
  (:'cleanup_user', 'authenticated', 'authenticated', 'sqa-cleanup@uatiappy.test', '', now(),
   '{"provider":"email","providers":["email"],"role":"FUNCIONARIO","provisioned_by_admin":true,"employee_creation_attempt_id":"eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1"}', '{}', now(), now());

insert into public.employee_creation_audit(id, actor_id, email_sha256, outcome, detail_code)
values (
  :'duplicate_attempt', :'audit_actor',
  encode(extensions.digest('sqa-duplicate@uatiappy.test', 'sha256'), 'hex'),
  'PENDING', 'DUPLICATE_FIXTURE'
);
select extensions.is(
  public.reconcile_employee_creation_by_email_hash(
    :'duplicate_attempt'::uuid,
    encode(extensions.digest('sqa-duplicate@uatiappy.test', 'sha256'), 'hex')
  ) ->> 'status',
  'DUPLICATE',
  'existing account without an exact pending attempt is rejected as duplicate'
);
select extensions.is(
  (select outcome from public.employee_creation_audit where id = :'duplicate_attempt'),
  'FAILURE',
  'duplicate creation attempt is never marked SUCCESS'
);
select extensions.is(
  (select detail_code from public.employee_creation_audit where id = :'duplicate_attempt'),
  'DUPLICATE_EMAIL',
  'duplicate attempt has an explicit audit outcome'
);

insert into public.employee_creation_audit(id, actor_id, email_sha256, outcome, detail_code, created_at)
values
  (:'recovery_attempt', :'audit_actor', encode(extensions.digest('sqa-recovery@uatiappy.test', 'sha256'), 'hex'),
   'PENDING', 'INTERRUPTED_CREATE', now() - interval '2 minutes'),
  (:'recovery_retry', :'audit_actor', encode(extensions.digest('sqa-recovery@uatiappy.test', 'sha256'), 'hex'),
   'PENDING', 'RETRY_REQUEST', now());

select extensions.is(
  public.reconcile_employee_creation_by_email_hash(
    :'recovery_retry'::uuid,
    encode(extensions.digest('sqa-recovery@uatiappy.test', 'sha256'), 'hex')
  ) ->> 'status',
  'RECOVERED',
  'retry recovers only the exact earlier attempt referenced by Auth metadata'
);
select extensions.is(
  (select outcome from public.employee_creation_audit where id = :'recovery_attempt'),
  'SUCCESS',
  'original interrupted attempt is marked SUCCESS'
);
select extensions.is(
  (select account_user_id from public.employee_creation_audit where id = :'recovery_attempt'),
  :'recovery_user'::uuid,
  'recovered account is linked to the original attempt'
);
select extensions.is(
  (select outcome from public.employee_creation_audit where id = :'recovery_retry'),
  'FAILURE',
  'recovery retry is not recorded as another successful creation'
);

insert into public.employee_creation_audit(id, actor_id, email_sha256, outcome, detail_code)
values (
  :'record_attempt', :'audit_actor',
  encode(extensions.digest('sqa-record@uatiappy.test', 'sha256'), 'hex'),
  'PENDING', 'RECORD_FIXTURE'
);
select extensions.lives_ok(
  format('select public.record_employee_creation_account(%L, %L)', :'record_attempt', :'record_user'),
  'normal audit finalization accepts only the account carrying the exact attempt UUID'
);
select extensions.ok(
  exists (
    select 1 from public.employee_creation_audit
    where id = :'record_attempt' and outcome = 'SUCCESS'
      and account_user_id = :'record_user'::uuid
  ),
  'normal audit finalization stores the exact account-to-attempt link'
);

insert into public.employee_creation_audit(id, actor_id, email_sha256, outcome, detail_code, created_at)
values
  (:'cleanup_recovery_attempt', :'audit_actor', encode(extensions.digest('sqa-cleanup@uatiappy.test', 'sha256'), 'hex'),
   'PENDING', 'CLEANUP_RECOVERY_FIXTURE', now() - interval '20 minutes'),
  (:'cleanup_timeout_attempt', :'audit_actor', encode(extensions.digest('sqa-no-account@uatiappy.test', 'sha256'), 'hex'),
   'PENDING', 'CLEANUP_TIMEOUT_FIXTURE', now() - interval '20 minutes');

select public.cleanup_employee_creation_audit();
select extensions.ok(
  exists (
    select 1 from public.employee_creation_audit_cleanup_runs
    where status = 'SUCCESS' and finished_at is not null
      and pending_finalized = 2 and records_deleted = 0
  ),
  'successful cleanup records finish time and both finalization counters'
);
select extensions.ok(
  exists (
    select 1 from public.employee_creation_audit
    where id = :'cleanup_recovery_attempt'
      and outcome = 'SUCCESS' and account_user_id = :'cleanup_user'::uuid
  ),
  'cleanup reconciles only the account with the exact attempt metadata'
);
select extensions.is(
  (select outcome from public.employee_creation_audit where id = :'cleanup_timeout_attempt'),
  'FAILURE',
  'cleanup finalizes stale attempts without a correlated Auth account as failures'
);

create or replace function public.test_fail_audit_cleanup_delete()
returns trigger language plpgsql as $$
begin
  raise exception 'sensitive simulated cleanup failure';
end;
$$;
create trigger test_fail_audit_cleanup_delete
before delete on public.employee_creation_audit
for each row execute function public.test_fail_audit_cleanup_delete();

insert into public.employee_creation_audit(actor_id, outcome, detail_code, created_at)
values (:'audit_actor', 'SUCCESS', 'SIMULATED_OLD_AUDIT', now() - interval '100 days');

select extensions.is(
  public.cleanup_employee_creation_audit(),
  -1,
  'cleanup returns a failure sentinel instead of rolling back its observability record'
);
select extensions.ok(
  exists (
    select 1 from public.employee_creation_audit_cleanup_runs
    where status = 'FAILURE' and finished_at is not null
      and error_message like 'SQLSTATE=%'
      and error_message not like '%sensitive simulated cleanup failure%'
  ),
  'cleanup failure is durably recorded with safe diagnostic information'
);

drop trigger test_fail_audit_cleanup_delete on public.employee_creation_audit;
drop function public.test_fail_audit_cleanup_delete();

insert into public.employee_creation_audit(actor_id, outcome, detail_code)
values (:'audit_actor', 'SUCCESS', 'PRESERVE_ON_ACTOR_DELETE');
delete from auth.users where id = :'audit_actor';
select extensions.is(
  (select count(*)::int from public.employee_creation_audit where detail_code = 'PRESERVE_ON_ACTOR_DELETE'),
  1,
  'audit history survives deletion of its actor account'
);
select extensions.is(
  (select actor_id from public.employee_creation_audit where detail_code = 'PRESERVE_ON_ACTOR_DELETE'),
  null::uuid,
  'deleted actor is anonymized without deleting the audit row'
);

select * from extensions.finish();
rollback;
