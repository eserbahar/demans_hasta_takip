-- Account deletion in two stages: the account is locked and its data hidden at
-- once, and permanently deleted after 30 days unless the user cancels.
-- Run in the Supabase SQL editor after 003; safe to run again.

begin;

-- Not user-writable: 003 limits which profile columns users can update.
alter table public.profiles add column if not exists deletion_requested_at timestamptz;

create or replace function public.is_active_user()
returns boolean
security definer
set search_path = public
stable
language sql
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and is_active = true
      and deletion_requested_at is null
  );
$$;

create or replace function public.has_patient_access(target_patient_id uuid)
returns boolean
security definer
set search_path = public
stable
language sql
as $$
  select public.is_active_user() and exists (
    select 1
    from public.patient_access
    where patient_id = target_patient_id
      and user_id = auth.uid()
  );
$$;

create or replace function public.can_manage_patient_access(target_patient_id uuid)
returns boolean
security definer
set search_path = public
stable
language sql
as $$
  select public.is_active_user() and (
    exists (
      select 1
      from public.patient_access
      where patient_id = target_patient_id
        and user_id = auth.uid()
        and role in ('admin', 'doctor')
    ) or exists (
      select 1
      from public.patients
      where id = target_patient_id
        and created_by = auth.uid()
    )
  );
$$;

-- These policies let creators in without going through the functions above.
alter policy patients_select_authorized on public.patients
using (public.has_patient_access(id) or (created_by = auth.uid() and public.is_active_user()));

alter policy patients_insert_authenticated on public.patients
with check (created_by = auth.uid() and public.is_active_user());

alter policy patients_delete_creator on public.patients
using (created_by = auth.uid() and public.is_active_user());

-- Locks the caller's account and returns when it will be permanently deleted.
-- Asking again does not extend the period.
create or replace function public.request_account_deletion()
returns timestamptz
security definer
set search_path = public
language sql
as $$
  update public.profiles
  set deletion_requested_at = coalesce(deletion_requested_at, now())
  where id = auth.uid()
  returning deletion_requested_at + interval '30 days';
$$;

create or replace function public.cancel_account_deletion()
returns void
security definer
set search_path = public
language sql
as $$
  update public.profiles
  set deletion_requested_at = null
  where id = auth.uid();
$$;

-- Permanently deletes accounts whose 30 days are over, with the patients they
-- created; everything recorded for those patients is removed by cascade.
create or replace function public.purge_deleted_accounts()
returns integer
security definer
set search_path = public
language plpgsql
as $$
declare
  account_id uuid;
  purged integer := 0;
begin
  for account_id in
    select id from public.profiles
    where deletion_requested_at < now() - interval '30 days'
  loop
    begin
      delete from public.patients where created_by = account_id;
      delete from auth.users where id = account_id;
      purged := purged + 1;
    exception when others then
      -- One failing account must not block the others.
      raise warning 'Account % could not be purged: %', account_id, sqlerrm;
    end;
  end loop;
  return purged;
end;
$$;

revoke execute on function public.purge_deleted_accounts() from public, anon, authenticated;
revoke execute on function public.request_account_deletion() from public, anon;
revoke execute on function public.cancel_account_deletion() from public, anon;
grant execute on function public.request_account_deletion() to authenticated;
grant execute on function public.cancel_account_deletion() to authenticated;

commit;

-- Every day at 03:15 UTC. Scheduling the same name again replaces the job.
create extension if not exists pg_cron;
select cron.schedule(
  'purge-deleted-accounts',
  '15 3 * * *',
  'select public.purge_deleted_accounts()'
);
