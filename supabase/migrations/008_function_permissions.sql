-- Tightens who may call which database function (Supabase Security Advisor).
-- Changes no data and needs no app update; safe to run again.

begin;

alter function public.set_updated_at() set search_path = public;
alter function public.time_slot_for(time) set search_path = public;

-- Trigger functions run by themselves; nobody needs to call them.
revoke execute on function public.set_updated_at() from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.snapshot_medication() from public, anon, authenticated;

-- Created by Supabase itself in some projects.
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
  end if;
end;
$$;

-- The access rules call these for signed-in users only.
revoke execute on function public.is_active_user() from public, anon;
revoke execute on function public.has_patient_access(uuid) from public, anon;
revoke execute on function public.can_manage_patient_access(uuid) from public, anon;
revoke execute on function public.time_slot_for(time) from public, anon;
grant execute on function public.is_active_user() to authenticated;
grant execute on function public.has_patient_access(uuid) to authenticated;
grant execute on function public.can_manage_patient_access(uuid) to authenticated;
grant execute on function public.time_slot_for(time) to authenticated;

-- Row level security already hides everything from visitors without a login;
-- this also removes their table permissions.
revoke all on all tables in schema public from anon;

commit;
