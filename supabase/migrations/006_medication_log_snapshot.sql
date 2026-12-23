-- Every medication log keeps the name, dose and planned time as they were when
-- it was recorded, so editing a medication never changes its history.
-- Run in the Supabase SQL editor before publishing an app version that reads
-- these columns; safe to run again.

begin;

alter table public.medication_logs add column if not exists medication_name text;
alter table public.medication_logs add column if not exists dosage text;
alter table public.medication_logs add column if not exists planned_time time;

-- The app sends what the caregiver saw on screen; anything missing (older app
-- versions) is filled in from the medication itself.
create or replace function public.snapshot_medication()
returns trigger
set search_path = public
language plpgsql
as $$
begin
  select coalesce(new.medication_name, name),
         coalesce(new.dosage, dosage),
         coalesce(new.planned_time, scheduled_time)
  into new.medication_name, new.dosage, new.planned_time
  from public.medications medication
  where medication.id = new.medication_id;
  return new;
end;
$$;

drop trigger if exists medication_logs_snapshot on public.medication_logs;
create trigger medication_logs_snapshot
before insert on public.medication_logs
for each row execute function public.snapshot_medication();

-- Medications could not be edited before this, so their current values are the
-- ones that applied to every existing log.
update public.medication_logs log
set medication_name = medication.name,
    dosage = medication.dosage,
    planned_time = medication.scheduled_time
from public.medications medication
where medication.id = log.medication_id
  and log.medication_name is null;

-- Value for the legacy medications.time_slot column (same as the app).
create or replace function public.time_slot_for(p_time time)
returns text
immutable
language sql
as $$
  select case
    when p_time >= '05:00' and p_time < '11:00' then 'Sabah'
    when p_time >= '11:00' and p_time < '17:00' then 'Öğle'
    when p_time >= '17:00' and p_time < '21:00' then 'Akşam'
    else 'Gece'
  end;
$$;

-- Changes a medicine and its daily times in one transaction. p_ids are the
-- rows of that medicine. A changed time reuses its row, so a dose already
-- given today stays given; extra times are added and dropped ones deactivated.
-- Runs with the caller's rights, so row level security applies.
create or replace function public.update_medication(
  p_ids uuid[], p_name text, p_dosage text, p_times time[]
)
returns void
security invoker
set search_path = public
language plpgsql
as $$
declare
  patient uuid;
  dropped uuid[];
  added time[];
  slot_time time;
  i integer;
begin
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_dosage), '') = ''
     or coalesce(cardinality(p_times), 0) = 0 then
    raise exception 'name, dosage and at least one time are required';
  end if;

  perform 1 from medications where id = any(p_ids) for update;
  select patient_id into patient
  from medications where id = any(p_ids) and is_active limit 1;
  if patient is null then
    raise exception 'medication not found';
  end if;

  select coalesce(array_agg(id order by scheduled_time), '{}') into dropped
  from medications
  where id = any(p_ids) and patient_id = patient and is_active
    and scheduled_time <> all(p_times);

  select coalesce(array_agg(t order by t), '{}') into added
  from (select distinct unnest(p_times) as t) wanted
  where not exists (
    select 1 from medications
    where patient_id = patient and is_active and scheduled_time = t
      and (id = any(p_ids) or (name = trim(p_name) and dosage = trim(p_dosage)))
  );

  update medications set name = trim(p_name), dosage = trim(p_dosage)
  where id = any(p_ids) and patient_id = patient and is_active;

  for i in 1..greatest(cardinality(dropped), cardinality(added)) loop
    if i > cardinality(added) then
      update medications set is_active = false where id = dropped[i];
      continue;
    end if;
    slot_time := added[i];
    if i <= cardinality(dropped) then
      update medications
      set scheduled_time = slot_time, time_slot = public.time_slot_for(slot_time)
      where id = dropped[i];
    else
      insert into medications (patient_id, name, dosage, time_slot, scheduled_time, created_by)
      values (patient, trim(p_name), trim(p_dosage), public.time_slot_for(slot_time),
              slot_time, auth.uid());
    end if;
  end loop;
end;
$$;

revoke all on function public.update_medication(uuid[], text, text, time[]) from public, anon;
grant execute on function public.update_medication(uuid[], text, text, time[]) to authenticated;

commit;

notify pgrst, 'reload schema';
