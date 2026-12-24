-- Demans Takip: leaves only the two demo patients in the test account.
-- PERMANENT: patients that the test account itself added
-- are deleted with all of their entries.
-- Patients added by another account are not deleted; the test account only
-- loses access to them. Run demo_data.sql first.

-- Replace TEST_HESABI_E_POSTASI (everywhere in this file) with the email of the
-- test account first. Do not commit the real address: this repository is public.

begin;

do $$
declare
  u uuid;
begin
  select id into u from auth.users where email = 'TEST_HESABI_E_POSTASI';
  if (select count(*) from public.patients
      where id::text like 'de300000-%' and created_by = u) <> 2 then
    raise exception 'Demo patients not found: run demo_data.sql first';
  end if;

  delete from public.patient_access a
  using public.patients patient
  where patient.id = a.patient_id and a.user_id = u and patient.created_by <> u;

  delete from public.patients
  where created_by = u and id::text not like 'de300000-%';
end;
$$;

commit;

select full_name as kalan_hastalar
from public.patients
where created_by = (select id from auth.users where email = 'TEST_HESABI_E_POSTASI')
order by full_name;
