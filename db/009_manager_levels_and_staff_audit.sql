-- Four permission levels (shared version 26): staff, manager1 (no costs), manager2 (sees costs), admin.
alter table public.staff drop constraint if exists staff_role_check;
update public.staff set role='manager1' where role='manager';
alter table public.staff add constraint staff_role_check check (role = any (array['staff','manager1','manager2','admin']));
-- cost access: manager2 and admin
create or replace function public.is_manager() returns boolean language sql stable security definer set search_path to 'public'
  as $$ select exists (select 1 from public.staff s where s.email = public.my_email() and s.active and s.role in ('manager2','admin')) $$;
-- every change to the staff list is kept in the audit table, whoever makes it and however it is made
create or replace function public.staff_audit() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  insert into public.audit (who, tbl, row_id, op, before, after)
    values (public.my_email(), 'staff', coalesce(case when tg_op='DELETE' then old.email else new.email end,''), tg_op,
            case when tg_op='INSERT' then null else to_jsonb(old) end, case when tg_op='DELETE' then null else to_jsonb(new) end);
  return null;
end $$;
revoke all on function public.staff_audit() from public, anon, authenticated;
drop trigger if exists staff_audit on public.staff;
create trigger staff_audit after insert or update or delete on public.staff for each row execute function public.staff_audit();
