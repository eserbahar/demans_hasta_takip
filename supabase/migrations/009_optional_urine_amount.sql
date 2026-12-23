-- The app no longer asks for the amount of urine; existing amounts are kept.
-- Run in the Supabase SQL editor before publishing the app version without the
-- field; safe to run again. Older app versions can still store an amount.
alter table public.urine_entries alter column amount_ml drop not null;
