-- One-time, server-only bootstrap for the first UatiAppy administrator.
-- The advisory transaction lock prevents concurrent first-admin promotions.
begin;

create or replace function public.bootstrap_initial_administrator(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $bootstrap$
declare
  v_user_email text;
  v_profile public.employee_profiles%rowtype;
begin
  if p_user_id is null then
    raise exception 'Identificador do usuário obrigatório.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('uatiappy_initial_admin_bootstrap', 0)
  );

  if exists (
    select 1 from public.employee_profiles
    where role = 'ADMINISTRADOR' or account_status = 'ACTIVE'
  ) then
    raise exception 'Bootstrap encerrado: já existe perfil administrativo ou conta ativa.';
  end if;

  select u.email into v_user_email
  from auth.users u
  where u.id = p_user_id
    and u.email_confirmed_at is not null
  for update;

  if not found then
    raise exception 'Conta Auth não encontrada ou e-mail ainda não confirmado.';
  end if;

  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object(
      'role', 'ADMINISTRADOR',
      'provisioned_by_admin', true
    ),
    updated_at = now()
  where id = p_user_id;

  select * into v_profile
  from public.employee_profiles
  where user_id = p_user_id;

  if not found
     or v_profile.role <> 'ADMINISTRADOR'
     or v_profile.account_status <> 'ACTIVE' then
    raise exception 'O perfil administrativo não foi criado corretamente pelo gatilho.';
  end if;

  return jsonb_build_object(
    'user_id', v_profile.user_id,
    'email', v_user_email,
    'role', v_profile.role,
    'account_status', v_profile.account_status
  );
end;
$bootstrap$;

revoke all on function public.bootstrap_initial_administrator(uuid) from public, anon, authenticated;
grant execute on function public.bootstrap_initial_administrator(uuid) to service_role, postgres;

commit;
