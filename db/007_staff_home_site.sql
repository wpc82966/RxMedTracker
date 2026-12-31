-- Staff screen: where each person usually works (shared version 20).
alter table public.staff add column if not exists home_site text not null default '';
