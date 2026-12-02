
-- One-time, server-only bootstrap for the first UatiAppy administrator.
-- The bootstrap secret is never stored in PostgreSQL; only the Edge Function reads it.

create table if not exists public.initial_admin_bootstrap_state (
  singleton boolean primary key default true check (singleton),
  status text not null default 'NOT_STARTED'
    check (status in ('NOT_STARTED', 'IN_PROGRESS', 'COMPLETED')),
  attempt_id uuid,
  email text,
  lease_expires_at timestamptz,
  user_id uuid references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  constraint initial_admin_bootstrap_state_consistency check (
    (status = 'NOT_STARTED' and attempt_id is null and email is null and user_id is null and completed_at is null)
    or (status = 'IN_PROGRESS' and attempt_id is not null and email is not null and user_id is null and completed_at is null)
    or (status = 'COMPLETED' and attempt_id is not null and email is not null and user_id is not null and completed_at is not null)
  )
);

insert into public.initial_admin_bootstrap_state(singleton)
values (true)
on conflict (singleton) do nothing;

alter table public.initial_admin_bootstrap_state enable row level security;
revoke all on public.initial_admin_bootstrap_state from public, anon, authenticated, service_role;

create or replace function public.claim_initial_admin_bootstrap(p_email text)
returns table(claimed boolean, state text, attempt_id uuid, user_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_state public.initial_admin_bootstrap_state%rowtype;
  v_email text := lower(trim(coalesce(p_email, '')));
begin
  if length(v_email) > 254 or v_email !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then
    raise exception 'E-mail inválido.' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('uatiappy-initial-admin-bootstrap', 0));
  select * into v_state
  from public.initial_admin_bootstrap_state
  where singleton = true
  for update;

  if v_state.status = 'COMPLETED' then
    return query select false, v_state.status, v_state.attempt_id, v_state.user_id;
    return;
  end if;

  if v_state.status = 'NOT_STARTED' then
    if exists (
      select 1 from public.employee_profiles
      where role = 'ADMINISTRADOR'
    ) then
      return query select false, 'ADMIN_ALREADY_EXISTS'::text, null::uuid, null::uuid;
      return;
    end if;

    update public.initial_admin_bootstrap_state
    set status = 'IN_PROGRESS',
        attempt_id = gen_random_uuid(),
        email = v_email,
        lease_expires_at = now() + interval '10 minutes'
    where singleton = true
    returning * into v_state;
  else
    if v_state.email <> v_email then
      return query select false, 'EMAIL_MISMATCH'::text, v_state.attempt_id, null::uuid;
      return;
    end if;
    if v_state.lease_expires_at > now() then
      return query select false, 'IN_PROGRESS'::text, v_state.attempt_id, null::uuid;
      return;
    end if;

    -- Reuse the same attempt UUID after lease expiry so an Auth metadata update
    -- interrupted by a network/process failure can be recovered safely.
    update public.initial_admin_bootstrap_state
    set lease_expires_at = now() + interval '10 minutes'
    where singleton = true
    returning * into v_state;
  end if;

  return query select true, v_state.status, v_state.attempt_id, null::uuid;
end;
$$;

create or replace function public.complete_initial_admin_bootstrap(
  p_attempt_id uuid,
  p_user_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_state public.initial_admin_bootstrap_state%rowtype;
  v_auth_user auth.users%rowtype;
begin
  perform pg_advisory_xact_lock(hashtextextended('uatiappy-initial-admin-bootstrap', 0));
  select * into v_state
  from public.initial_admin_bootstrap_state
  where singleton = true
  for update;

  if v_state.status = 'COMPLETED' then
    return v_state.user_id = p_user_id and v_state.attempt_id = p_attempt_id;
  end if;
  if v_state.status <> 'IN_PROGRESS' or v_state.attempt_id <> p_attempt_id then
    raise exception 'Tentativa de bootstrap inválida.' using errcode = '42501';
  end if;

  select * into v_auth_user
  from auth.users
  where id = p_user_id
    and lower(email) = v_state.email
    and raw_app_meta_data ->> 'role' = 'ADMINISTRADOR'
    and raw_app_meta_data ->> 'provisioned_by_admin' = 'true'
    and raw_app_meta_data ->> 'initial_admin_bootstrap_attempt_id' = p_attempt_id::text;

  if not found then
    raise exception 'Conta Auth não corresponde à tentativa de bootstrap.' using errcode = '42501';
  end if;

  -- Activate only the administrator correlated to this validated bootstrap.
  -- Never reactivate an account explicitly marked as BLOCKED.
  update public.employee_profiles
  set account_status = 'ACTIVE'
  where user_id = p_user_id
    and role = 'ADMINISTRADOR'
    and account_status <> 'BLOCKED';

  if not found then
    raise exception 'Perfil administrativo não foi provisionado ou está bloqueado.'
      using errcode = '23514';
  end if;

  update public.initial_admin_bootstrap_state
  set status = 'COMPLETED',
      user_id = p_user_id,
      lease_expires_at = null,
      completed_at = now()
  where singleton = true;

  return true;
end;
$$;

create or replace function public.release_initial_admin_bootstrap(p_attempt_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_state public.initial_admin_bootstrap_state%rowtype;
begin
  perform pg_advisory_xact_lock(hashtextextended('uatiappy-initial-admin-bootstrap', 0));
  select * into v_state
  from public.initial_admin_bootstrap_state
  where singleton = true
  for update;

  if v_state.status <> 'IN_PROGRESS' or v_state.attempt_id <> p_attempt_id then
    return false;
  end if;

  -- Never release a reservation if Auth may already contain the account.
  if exists (
    select 1 from auth.users
    where raw_app_meta_data ->> 'initial_admin_bootstrap_attempt_id' = p_attempt_id::text
  ) then
    return false;
  end if;

  update public.initial_admin_bootstrap_state
  set status = 'NOT_STARTED',
      attempt_id = null,
      email = null,
      lease_expires_at = null
  where singleton = true;
  return true;
end;
$$;

revoke all on function public.release_initial_admin_bootstrap(uuid) from public, anon, authenticated;
grant execute on function public.release_initial_admin_bootstrap(uuid) to service_role;
revoke all on function public.claim_initial_admin_bootstrap(text) from public, anon, authenticated;
revoke all on function public.complete_initial_admin_bootstrap(uuid, uuid) from public, anon, authenticated;
grant execute on function public.claim_initial_admin_bootstrap(text) to service_role;
grant execute on function public.complete_initial_admin_bootstrap(uuid, uuid) to service_role;
