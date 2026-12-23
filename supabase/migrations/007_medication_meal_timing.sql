-- Whether a medication is taken on an empty ('ac') or a full ('tok') stomach;
-- null when not specified. Run in the Supabase SQL editor after 006 and before
-- publishing the app version that uses it; safe to run again.

begin;

alter table public.medications add column if not exists meal_timing text;
alter table public.medications drop constraint if exists medications_meal_timing_check;
alter table public.medications add constraint medications_meal_timing_check
check (meal_timing in ('ac', 'tok'));

-- Replaced by the version below; no published app version called it.
drop function if exists public.update_medication(uuid[], text, text, time[]);

-- Changes a medicine and its daily times in one transaction. p_ids are the
-- rows of that medicine. A changed time reuses its row, so a dose already
-- given today stays given; extra times are added and dropped ones deactivated.
-- Runs with the caller's rights, so row level security applies.
create or replace function public.update_medication(
  p_ids uuid[], p_name text, p_dosage text, p_times time[], p_meal_timing text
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

  update medications
  set name = trim(p_name), dosage = trim(p_dosage), meal_timing = p_meal_timing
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
      insert into medications (
        patient_id, name, dosage, time_slot, scheduled_time, meal_timing, created_by
      )
      values (patient, trim(p_name), trim(p_dosage), public.time_slot_for(slot_time),
              slot_time, p_meal_timing, auth.uid());
    end if;
  end loop;
end;
$$;

revoke all on function public.update_medication(uuid[], text, text, time[], text) from public, anon;
grant execute on function public.update_medication(uuid[], text, text, time[], text) to authenticated;

commit;

notify pgrst, 'reload schema';
