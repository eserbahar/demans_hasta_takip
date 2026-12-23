-- Users must not be able to choose or change their own role, or reactivate a
-- deactivated profile. Run once in the Supabase SQL editor; safe to run again.

begin;

-- New accounts are always caregivers. The role in the sign-up metadata is
-- supplied by the client, so it is ignored.
create or replace function public.handle_new_user()
returns trigger
security definer
set search_path = public
language plpgsql
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      nullif(split_part(new.email, '@', 1), ''),
      'Kullanıcı'
    ),
    'caregiver'
  );
  return new;
end;
$$;

-- Row level security already limits users to their own profile; this limits
-- which columns of it they can change.
revoke insert, update, delete, truncate on public.profiles from anon, authenticated;
grant update (full_name, phone, avatar_url) on public.profiles to authenticated;

commit;
