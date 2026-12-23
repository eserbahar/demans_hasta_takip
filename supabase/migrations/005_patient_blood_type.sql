-- Optional blood type on the patient profile. Run in the Supabase SQL editor
-- before publishing an app version that reads it; safe to run again.

alter table public.patients add column if not exists blood_type text;

alter table public.patients drop constraint if exists patients_blood_type_valid;
alter table public.patients add constraint patients_blood_type_valid
  check (blood_type in ('0+', '0-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'));

-- Makes the API see the new column at once.
notify pgrst, 'reload schema';
