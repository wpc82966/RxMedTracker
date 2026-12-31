-- For the Staff screen. Run after 003. Also deploy db/functions/staff-invite as an Edge Function (verify_jwt off; it checks the caller itself).
create or replace function public.staff_status()
returns table (email text, invited_at timestamptz, last_sign_in_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select lower(u.email)::text, coalesce(u.invited_at, u.created_at), u.last_sign_in_at
  from auth.users u
  where public.is_manager()
$$;
revoke execute on function public.staff_status() from public, anon;
grant execute on function public.staff_status() to authenticated;

create or replace function public.keep_one_manager() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (tg_op = 'DELETE' or new.role <> 'manager' or not new.active)
     and old.role = 'manager' and old.active
     and not exists (select 1 from public.staff s where s.role = 'manager' and s.active and s.email <> old.email) then
    raise exception 'There must always be at least one active manager.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;
revoke execute on function public.keep_one_manager() from public, anon, authenticated;
drop trigger if exists keep_one_manager on public.staff;
create trigger keep_one_manager before update or delete on public.staff for each row execute function public.keep_one_manager();
alter table public.staff add column if not exists invited_at timestamptz;
