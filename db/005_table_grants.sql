-- Run after 004. Signed-in users need table permission before the row rules are consulted; the row rules still decide what each person sees.
grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on public.staff, public.cartons, public.manifests, public.orders, public.items, public.settings, public.costs to authenticated;
grant select, insert on public.activity, public.scan_problems to authenticated;
grant select, insert, delete on public.cost_inbox to authenticated;
grant select on public.audit to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant select, update on public.staff to service_role;
revoke truncate, references, trigger on all tables in schema public from authenticated, anon;
