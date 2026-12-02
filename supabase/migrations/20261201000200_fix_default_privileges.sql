-- UatiAppy: remove excessive API and default privileges in public.
-- Keep client access explicit and continue enforcing row-level access through RLS.

begin;

-- Existing application tables: clients can read the MVP data; message creation
-- is the only direct client-side write supported by the current schema.
revoke all privileges on all tables in schema public from anon, authenticated;

grant select on table
  public.employee_profiles,
  public.conversations,
  public.conversation_participants,
  public.messages
to authenticated;

grant insert on table public.messages to authenticated;

-- No client role needs direct sequence access or table-maintenance privileges.
revoke all privileges on all sequences in schema public from anon, authenticated;

-- Remove broad function execution inherited from the bad defaults, then
-- explicitly restore only the RPC/helper functions required by the application.
revoke execute on all functions in schema public from public, anon, authenticated;

grant execute on function public.is_active_employee() to authenticated, service_role;
grant execute on function public.is_active_administrator() to authenticated, service_role;
grant execute on function public.is_conversation_participant(uuid) to authenticated, service_role;
grant execute on function public.create_direct_conversation(uuid) to authenticated;

grant execute on function public.reserve_employee_creation_attempt(uuid, text, integer) to service_role;
grant execute on function public.set_employee_creation_email_hash(uuid, text) to service_role;
grant execute on function public.finish_employee_creation_attempt(uuid, text, text) to service_role;
grant execute on function public.set_employee_creation_email_hash(uuid, text) to service_role;
grant execute on function public.finish_employee_creation_attempt(uuid, text, text) to service_role;
grant execute on function public.reconcile_employee_creation_by_email_hash(uuid, text) to service_role;
grant execute on function public.record_employee_creation_account(uuid, uuid) to service_role;
grant execute on function public.cleanup_employee_creation_audit() to service_role, postgres;

-- Default ACLs are owner-specific. Harden both roles observed in the remote
-- database so future objects do not silently regain client privileges.
do $defaults$
declare
  v_role text;
  v_exists boolean;
  v_is_superuser boolean;
begin
  select rolsuper into v_is_superuser
  from pg_roles
  where rolname = current_user;

  foreach v_role in array array['postgres', 'supabase_admin'] loop
    select exists (
      select 1 from pg_roles where rolname = v_role
    ) into v_exists;

    if not v_exists then
      raise exception 'Required object owner role % does not exist', v_role;
    end if;

    if not coalesce(v_is_superuser, false)
       and not pg_has_role(current_user, v_role, 'MEMBER') then
      raise exception 'Migration role % cannot alter default privileges for %',
        current_user, v_role;
    end if;

    execute format(
      'alter default privileges for role %I in schema public revoke all on tables from anon, authenticated',
      v_role
    );
    execute format(
      'alter default privileges for role %I in schema public revoke all on sequences from anon, authenticated',
      v_role
    );
    execute format(
      'alter default privileges for role %I revoke execute on functions from public',
      v_role
    );
    execute format(
      'alter default privileges for role %I in schema public revoke execute on functions from public, anon, authenticated',
      v_role
    );
  end loop;
end;
$defaults$;

commit;
