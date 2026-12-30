-- Turn on live updates so every location sees a change within a second or two. Run after 001_setup.sql.
alter publication supabase_realtime add table public.cartons, public.manifests, public.orders, public.items, public.settings, public.activity;
