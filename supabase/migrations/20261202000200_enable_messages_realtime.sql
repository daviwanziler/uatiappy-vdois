-- Supabase Realtime publishes message INSERT events to subscribed clients.
-- Existing SELECT RLS on public.messages and participant checks remain the
-- authorization boundary; the channel filter in the browser is not security.
-- The managed Supabase environment provides the supabase_realtime publication.

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'messages'
    )
  then
    alter publication supabase_realtime add table public.messages;
  end if;
end
$$;
