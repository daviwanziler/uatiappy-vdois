-- Least-privilege grants for employee profile reads.
-- RLS remains the row-level authorization boundary for authenticated sessions.
alter table public.employee_profiles enable row level security;

revoke all on table public.employee_profiles from public, anon, authenticated;
grant select on table public.employee_profiles to authenticated;
grant select, insert, update on table public.employee_profiles to service_role;

drop policy if exists employee_profiles_read_self_or_admin on public.employee_profiles;
create policy employee_profiles_read_self_or_admin
on public.employee_profiles
for select
to authenticated
using (
  user_id = (select auth.uid())
  or public.is_active_administrator()
);
