-- Three permission levels (shared version 24): staff, manager (also sees costs), admin (also manages people).
alter table public.staff drop constraint if exists staff_role_check;
alter table public.staff add constraint staff_role_check check (role = any (array['staff','manager','admin']));
-- a manager or an admin: may see and change costs and read the audit trail
create or replace function public.is_manager() returns boolean language sql stable security definer set search_path to 'public'
  as $$ select exists (select 1 from public.staff s where s.email = public.my_email() and s.active and s.role in ('manager','admin')) $$;
-- an admin: the only level that may change the staff list
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path to 'public'
  as $$ select exists (select 1 from public.staff s where s.email = public.my_email() and s.active and s.role = 'admin') $$;
revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;
drop policy if exists staff_manage on public.staff;
create policy staff_manage on public.staff for all to authenticated using (public.is_admin()) with check (public.is_admin());
-- hard deletes are never used by the app; keep them to admins
drop policy if exists cartons_remove on public.cartons;     create policy cartons_remove on public.cartons for delete to authenticated using (public.is_admin());
drop policy if exists manifests_remove on public.manifests; create policy manifests_remove on public.manifests for delete to authenticated using (public.is_admin());
drop policy if exists orders_remove on public.orders;       create policy orders_remove on public.orders for delete to authenticated using (public.is_admin());
drop policy if exists items_remove on public.items;         create policy items_remove on public.items for delete to authenticated using (public.is_admin());
drop policy if exists settings_remove on public.settings;   create policy settings_remove on public.settings for delete to authenticated using (public.is_admin());
create or replace function public.staff_status() returns table(email text, invited_at timestamptz, last_sign_in_at timestamptz)
  language sql stable security definer set search_path to ''
  as $$ select lower(u.email)::text, coalesce(u.invited_at, u.created_at), u.last_sign_in_at from auth.users u where public.is_admin() $$;
create or replace function public.keep_one_manager() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  if (tg_op = 'DELETE' or new.role <> 'admin' or not new.active)
     and old.role = 'admin' and old.active
     and not exists (select 1 from public.staff s where s.role = 'admin' and s.active and s.email <> old.email) then
    raise exception 'There must always be at least one active admin.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;
