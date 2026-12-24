-- Demans Takip: fills the test account with two made-up patients and 90 days
-- of entries. Only these two patients are touched; nothing else is changed.
-- Run it again shortly before a review to bring the dates up to today: that
-- replaces the two demo patients, including anything testers added to them.

-- Replace TEST_HESABI_E_POSTASI (everywhere in this file) with the email of the
-- test account first. Do not commit the real address: this repository is public.

begin;

do $$
declare
  test_email constant text := 'TEST_HESABI_E_POSTASI';
  tz constant text := 'Europe/Istanbul';
  fatma constant uuid := 'de300000-0000-4000-8000-000000000001';
  mehmet constant uuid := 'de300000-0000-4000-8000-000000000002';
  u uuid;
  access public.access_role;
  p uuid;
  is_fatma boolean;
  d date;
  age integer;       -- days ago
  good boolean;      -- a good or a difficult day
  med record;
  meal record;
  drink record;
  h integer;
  r integer;
begin
  select a.id, pr.role::text::public.access_role into u, access
  from auth.users a join public.profiles pr on pr.id = a.id
  where a.email = test_email;
  if u is null then
    raise exception 'Test account % not found', test_email;
  end if;

  perform setseed(0.42);
  delete from public.patients where id in (fatma, mehmet);

  insert into public.patients
    (id, full_name, birth_date, blood_type, medical_conditions, emergency_contact,
     caregiver_name, notes, created_by)
  values
    (fatma, 'Fatma Yılmaz', '1948-05-14', 'A+', '{Alzheimer,Hipertansiyon,Diyabet}',
     'Ayşe Yılmaz, 0555 000 00 00', 'Ayşe Yılmaz',
     'Kurgusal hasta. Sabah yürüyüşünü ve eski Türk müziğini sever.', u),
    (mehmet, 'Mehmet Kaya', '1944-11-02', '0+', '{"Vasküler demans"}',
     'Zeynep Kaya, 0555 000 00 01', 'Zeynep Kaya',
     'Kurgusal hasta. Akşamları huzursuz olabilir.', u);

  insert into public.patient_access (patient_id, user_id, role, granted_by)
  values (fatma, u, access, u), (mehmet, u, access, u);

  insert into public.medications
    (patient_id, name, dosage, time_slot, scheduled_time, meal_timing, created_by)
  values
    (fatma, 'Metformin', '500 mg', 'Sabah', '08:00', 'tok', u),
    (fatma, 'Amlodipin', '5 mg', 'Sabah', '09:00', 'tok', u),
    (fatma, 'Metformin', '500 mg', 'Akşam', '18:00', 'tok', u),
    (fatma, 'Donepezil', '10 mg', 'Gece', '22:00', null, u),
    (mehmet, 'Memantin', '10 mg', 'Sabah', '09:00', null, u),
    (mehmet, 'Atorvastatin', '20 mg', 'Gece', '21:00', null, u);

  foreach p in array array[fatma, mehmet] loop
    is_fatma := p = fatma;
    for age in reverse 89..0 loop
      -- A few days without entries, as in real life, but not the last ones.
      continue when age > 3 and random() < 0.04;
      d := (now() at time zone tz)::date - age;
      good := random() < 0.7;

      for med in select id, scheduled_time from public.medications where patient_id = p loop
        if age = 0 or random() < 0.95 then
          insert into public.medication_logs
            (patient_id, medication_id, status, rating, logged_at, logged_by)
          values (p, med.id, 'taken', case when good then 5 else 3 + floor(random() * 2) end,
                  (d + med.scheduled_time + (floor(random() * 25) || ' minutes')::interval)
                    at time zone tz, u);
        end if;
      end loop;

      insert into public.vitals_entries
        (patient_id, rating, temperature_c, pulse_bpm, bp_systolic, bp_diastolic, logged_at, logged_by)
      values (p, case when good then 4 else 3 end,
              round((36.3 + random() * 0.6)::numeric, 1),
              66 + floor(random() * 14),
              -- Slowly settles over the three months.
              122 + floor(age / 6.0) + floor(random() * 10),
              74 + floor(age / 12.0) + floor(random() * 7),
              (d + time '09:30' + (floor(random() * 20) || ' minutes')::interval) at time zone tz, u);

      for meal in select * from (values ('Kahvaltı', time '08:20'), ('Öğle', time '12:40'),
                                        ('Akşam', time '18:40')) as m(name, at) loop
        r := case when good then 4 + floor(random() * 2) else 2 + floor(random() * 2) end;
        insert into public.nutrition_entries
          (patient_id, rating, meal_type, portion_percent, logged_at, logged_by)
        values (p, r, meal.name, case when r >= 5 then 100 when r = 4 then 75 when r = 3 then 50 else 25 end,
                (d + meal.at + (floor(random() * 15) || ' minutes')::interval) at time zone tz, u);
      end loop;

      for drink in select * from (values ('Çay', 200, time '08:30', 1.0), ('Su', 200, time '10:45', 1.0),
                                         ('Çorba', 250, time '12:45', 0.6), ('Su', 400, time '15:30', 0.8),
                                         ('Ayran', 200, time '18:45', 0.5)) as x(type, ml, at, chance) loop
        if random() < drink.chance then
          insert into public.fluid_entries (patient_id, amount_ml, type, rating, logged_at, logged_by)
          values (p, drink.ml, drink.type, case when good then 4 else 3 end,
                  (d + drink.at + (floor(random() * 20) || ' minutes')::interval) at time zone tz, u);
        end if;
      end loop;

      foreach h in array array[7, 11, 14, 17, 20] loop
        if random() < 0.85 then
          insert into public.urine_entries (patient_id, status, rating, logged_at, logged_by)
          values (p, (array['Normal','Normal','Normal','Az / Koyu','Sıkıştırma / Kaçırma'])[1 + floor(random() * 5)::integer],
                  case when good then 4 else 3 end,
                  (d + make_time(h, floor(random() * 50)::integer, 0)) at time zone tz, u);
        end if;
      end loop;

      if random() < 0.7 then
        insert into public.bowel_entries (patient_id, consistency, rating, logged_at, logged_by)
        values (p, (array['Normal','Normal','Yumuşak','Sert'])[1 + floor(random() * 4)::integer],
                4, (d + time '09:50') at time zone tz, u);
      end if;

      if is_fatma or random() < 0.5 then
        insert into public.activity_entries
          (patient_id, category, duration_minutes, rating, logged_at, logged_by, notes)
        values (p, 'physical', (array[10, 20, 30])[1 + floor(random() * 3)::integer],
                case when good then 4 else 3 end, (d + time '10:15') at time zone tz, u,
                case when age % 7 = 1 then 'Parkta kısa yürüyüş yapıldı.' end);
      end if;
      if random() < 0.6 then
        insert into public.activity_entries
          (patient_id, category, duration_minutes, rating, logged_at, logged_by, notes)
        values (p, 'mental', (array[10, 20, 30])[1 + floor(random() * 3)::integer],
                case when good then 5 else 3 end, (d + time '11:15') at time zone tz, u,
                case when age % 6 = 2 then 'Eski fotoğraflara bakıldı.' end);
      end if;
      if random() < 0.45 then
        insert into public.activity_entries
          (patient_id, category, duration_minutes, rating, logged_at, logged_by, notes)
        values (p, 'social', (array[30, 60])[1 + floor(random() * 2)::integer],
                5, (d + time '16:15') at time zone tz, u,
                case when age % 5 = 3 then 'Torunları ziyarete geldi.' end);
      end if;
    end loop;

    -- Nothing in the future.
    delete from public.medication_logs where patient_id = p and logged_at > now();
    delete from public.vitals_entries where patient_id = p and logged_at > now();
    delete from public.nutrition_entries where patient_id = p and logged_at > now();
    delete from public.fluid_entries where patient_id = p and logged_at > now();
    delete from public.urine_entries where patient_id = p and logged_at > now();
    delete from public.bowel_entries where patient_id = p and logged_at > now();
    delete from public.activity_entries where patient_id = p and logged_at > now();
  end loop;
end;
$$;

commit;

-- Everything the test account can see, demo patients first.
select
  patient.full_name as hasta,
  patient.id::text like 'de300000-%' as demo,
  owner.email as ekleyen_hesap,
  (select count(*) from public.patient_access a
    where a.patient_id = patient.id and a.user_id <> tester.id) as erisen_diger_hesap,
  (select count(*) from public.medication_logs e where e.patient_id = patient.id)
  + (select count(*) from public.vitals_entries e where e.patient_id = patient.id)
  + (select count(*) from public.nutrition_entries e where e.patient_id = patient.id)
  + (select count(*) from public.fluid_entries e where e.patient_id = patient.id)
  + (select count(*) from public.urine_entries e where e.patient_id = patient.id)
  + (select count(*) from public.bowel_entries e where e.patient_id = patient.id)
  + (select count(*) from public.activity_entries e where e.patient_id = patient.id) as kayit_sayisi
from auth.users tester
join public.patients patient
  on patient.created_by = tester.id
  or exists (select 1 from public.patient_access a
             where a.patient_id = patient.id and a.user_id = tester.id)
join auth.users owner on owner.id = patient.created_by
where tester.email = 'TEST_HESABI_E_POSTASI'
order by demo desc, patient.full_name;
