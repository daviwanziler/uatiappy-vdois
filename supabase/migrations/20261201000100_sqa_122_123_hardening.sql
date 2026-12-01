-- SQA hardening for Issues #122 and #123.
-- Correlate recovery with the exact server-generated provisioning attempt, never
-- with email/time proximity alone. Persist cleanup failures without aborting the
-- statement that writes the failure record.

drop function if exists public.reconcile_employee_creation_by_email_hash(text);

create or replace function public.reconcile_employee_creation_by_email_hash(
  p_attempt_id uuid,
  p_email_sha256 text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $reconcile$
declare
  v_current_created_at timestamptz;
  v_user_id uuid;
  v_user_created_at timestamptz;
  v_user_attempt_id text;
  v_correlated_attempt_id uuid;
begin
  if p_attempt_id is null or p_email_sha256 is null or p_email_sha256 !~ '^[0-9a-f]{64}$' then
    raise exception 'Parâmetros de reconciliação inválidos.';
  end if;

  select a.created_at into v_current_created_at
  from public.employee_creation_audit a
  where a.id = p_attempt_id
    and a.email_sha256 = p_email_sha256
    and a.outcome = 'PENDING'
  for update;

  if not found then
    raise exception 'Tentativa atual pendente não encontrada.';
  end if;

  select u.id, u.created_at, u.raw_app_meta_data ->> 'employee_creation_attempt_id'
    into v_user_id, v_user_created_at, v_user_attempt_id
  from auth.users u
  where encode(extensions.digest(lower(btrim(u.email)), 'sha256'), 'hex') = p_email_sha256
  order by u.created_at desc
  limit 1;

  if not found then
    return jsonb_build_object('status', 'NOT_FOUND');
  end if;

  if v_user_attempt_id is not null
     and exists (
       select 1 from auth.users u
       where u.id = v_user_id
         and u.raw_app_meta_data ->> 'provisioned_by_admin' = 'true'
         and u.raw_app_meta_data ->> 'role' = 'FUNCIONARIO'
     ) then
    select a.id into v_correlated_attempt_id
    from public.employee_creation_audit a
    where a.id::text = v_user_attempt_id
      and a.id <> p_attempt_id
      and a.email_sha256 = p_email_sha256
      and a.outcome = 'PENDING'
      and a.account_user_id is null
      and a.created_at < v_current_created_at
      and a.created_at <= v_user_created_at
    for update;
  end if;

  if v_correlated_attempt_id is not null then
    update public.employee_creation_audit
    set account_user_id = v_user_id,
        outcome = 'SUCCESS',
        detail_code = 'ACCOUNT_CREATED_AUDIT_RECONCILED',
        finished_at = coalesce(finished_at, now())
    where id = v_correlated_attempt_id and outcome = 'PENDING';

    update public.employee_creation_audit
    set outcome = 'FAILURE',
        detail_code = 'RETRY_RECONCILED_PREVIOUS_ATTEMPT',
        finished_at = now()
    where id = p_attempt_id and outcome = 'PENDING';

    return jsonb_build_object('status', 'RECOVERED', 'user_id', v_user_id, 'attempt_id', v_correlated_attempt_id);
  end if;

  update public.employee_creation_audit
  set outcome = 'FAILURE', detail_code = 'DUPLICATE_EMAIL', finished_at = now()
  where id = p_attempt_id and outcome = 'PENDING';

  return jsonb_build_object('status', 'DUPLICATE');
end;
$reconcile$;

create or replace function public.record_employee_creation_account(
  p_attempt_id uuid,
  p_account_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $record$
begin
  if p_attempt_id is null or p_account_user_id is null then
    raise exception 'Identificadores obrigatórios.';
  end if;

  update public.employee_creation_audit a
  set account_user_id = p_account_user_id,
      outcome = 'SUCCESS',
      detail_code = 'ACCOUNT_CREATED',
      finished_at = now()
  where a.id = p_attempt_id
    and a.outcome = 'PENDING'
    and exists (
      select 1 from auth.users u
      where u.id = p_account_user_id
        and encode(extensions.digest(lower(btrim(u.email)), 'sha256'), 'hex') = a.email_sha256
        and u.raw_app_meta_data ->> 'provisioned_by_admin' = 'true'
        and u.raw_app_meta_data ->> 'role' = 'FUNCIONARIO'
        and u.raw_app_meta_data ->> 'employee_creation_attempt_id' = p_attempt_id::text
    );

  if not found then
    if exists (
      select 1
      from public.employee_creation_audit a
      join auth.users u on u.id = a.account_user_id
      where a.id = p_attempt_id
        and a.account_user_id = p_account_user_id
        and a.outcome = 'SUCCESS'
        and u.raw_app_meta_data ->> 'employee_creation_attempt_id' = p_attempt_id::text
    ) then
      return;
    end if;
    raise exception 'Tentativa pendente não encontrada ou não correlacionada à conta informada.';
  end if;
end;
$record$;

create or replace function public.cleanup_employee_creation_audit()
returns integer
language plpgsql
security definer
set search_path = ''
as $cleanup$
declare
  v_run_id bigint;
  v_reconciled integer := 0;
  v_timed_out integer := 0;
  v_pending integer := 0;
  v_deleted integer := 0;
begin
  insert into public.employee_creation_audit_cleanup_runs(status)
  values ('RUNNING') returning id into v_run_id;

  begin
    update public.employee_creation_audit a
    set account_user_id = u.id,
        outcome = 'SUCCESS',
        detail_code = 'ACCOUNT_CREATED_AUDIT_RECONCILED',
        finished_at = coalesce(a.finished_at, now())
    from auth.users u
    where a.outcome = 'PENDING'
      and a.account_user_id is null
      and a.created_at < now() - interval '15 minutes'
      and u.created_at >= a.created_at
      and u.raw_app_meta_data ->> 'employee_creation_attempt_id' = a.id::text
      and u.raw_app_meta_data ->> 'provisioned_by_admin' = 'true'
      and u.raw_app_meta_data ->> 'role' = 'FUNCIONARIO'
      and encode(extensions.digest(lower(btrim(u.email)), 'sha256'), 'hex') = a.email_sha256;
    get diagnostics v_reconciled = row_count;

    update public.employee_creation_audit
    set outcome = 'FAILURE',
        detail_code = 'AUDIT_FINALIZATION_TIMEOUT_NO_CORRELATED_ACCOUNT',
        finished_at = now()
    where outcome = 'PENDING'
      and account_user_id is null
      and created_at < now() - interval '15 minutes';
    get diagnostics v_timed_out = row_count;

    v_pending := v_reconciled + v_timed_out;

    delete from public.employee_creation_audit
    where created_at < now() - interval '90 days';
    get diagnostics v_deleted = row_count;

    update public.employee_creation_audit_cleanup_runs
    set finished_at = now(),
        pending_finalized = v_pending,
        records_deleted = v_deleted,
        status = 'SUCCESS',
        error_message = null
    where id = v_run_id;
  exception when others then
    update public.employee_creation_audit_cleanup_runs
    set finished_at = now(),
        status = 'FAILURE',
        error_message = left('SQLSTATE=' || sqlstate || '; cleanup operation failed', 1000)
    where id = v_run_id;
    return -1;
  end;

  return v_deleted;
end;
$cleanup$;

revoke all on function public.reconcile_employee_creation_by_email_hash(uuid, text) from public, anon, authenticated;
grant execute on function public.reconcile_employee_creation_by_email_hash(uuid, text) to service_role;
revoke all on function public.record_employee_creation_account(uuid, uuid) from public, anon, authenticated;
grant execute on function public.record_employee_creation_account(uuid, uuid) to service_role;
revoke all on function public.cleanup_employee_creation_audit() from public, anon, authenticated;
grant execute on function public.cleanup_employee_creation_audit() to service_role, postgres;
