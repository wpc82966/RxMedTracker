-- Costs screen (shared version 14). Costs stay readable by managers only.
-- Staff may learn WHICH products already have a cost (never the amount), so the app can list the ones that still need one.
create or replace function public.cost_keys() returns setof text language sql stable security definer set search_path=''
  as $$ select c.key from public.costs c where public.is_staff() $$;
revoke all on function public.cost_keys() from public, anon;
grant execute on function public.cost_keys() to authenticated;
-- Cost keys are owner|NDC: CFRC (clinics), JoseyKay (pharmacy), TADC (stock TADC bought on its own account).
-- The cost amounts themselves are loaded into the database only, never into this repository.
