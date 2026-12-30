-- Rx Meds Tracker shared database. Run once in the Supabase SQL editor of the project "rxmedtracker-test".
-- Inventory numbers only. No patient information of any kind belongs in any table here.
-- Access rule for every table: nothing is readable or writable unless the signed-in email is on the staff list.

-- ---------- who may use the app ----------
create table if not exists public.staff (
  email      text primary key check (email = lower(email)),
  full_name  text not null,
  role       text not null default 'staff' check (role in ('staff','manager')),
  active     boolean not null default true,
  added_at   timestamptz not null default now()
);

create or replace function public.my_email() returns text language sql stable
  as $$ select lower(coalesce(auth.jwt() ->> 'email', '')) $$;
create or replace function public.is_staff() returns boolean language sql stable security definer set search_path = public
  as $$ select exists (select 1 from public.staff s where s.email = public.my_email() and s.active) $$;
create or replace function public.is_manager() returns boolean language sql stable security definer set search_path = public
  as $$ select exists (select 1 from public.staff s where s.email = public.my_email() and s.active and s.role = 'manager') $$;

-- ---------- the records ----------
-- Each row keeps the app's own record in "data", plus a few plain columns for searching and for the rules below.
create table if not exists public.cartons (
  id         text primary key,
  side       text not null check (side in ('clinic','pharmacy')),
  ndc        text not null,
  serial     text not null default '',
  lot        text not null default '',
  site       text not null default '',
  status     text not null,
  removed    boolean not null default false,   -- an undone scan is marked removed, never deleted
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);
-- The same carton (same product and serial) can exist only once, across every location and both sides.
create unique index if not exists cartons_one_per_serial on public.cartons (ndc, serial) where serial <> '' and not removed;
create index if not exists cartons_site on public.cartons (side, site, status);
create index if not exists cartons_lot on public.cartons (lot);

create table if not exists public.manifests (
  id text primary key, to_site text not null, removed boolean not null default false, data jsonb not null,
  updated_at timestamptz not null default now(), updated_by text not null default '');
create table if not exists public.orders (
  id text primary key, removed boolean not null default false, data jsonb not null,
  updated_at timestamptz not null default now(), updated_by text not null default '');
create table if not exists public.items (
  code text primary key, removed boolean not null default false, data jsonb not null, needs_review boolean not null default false,
  updated_at timestamptz not null default now(), updated_by text not null default '');
create table if not exists public.settings (
  key text primary key, data jsonb not null,
  updated_at timestamptz not null default now(), updated_by text not null default '');
create table if not exists public.activity (
  id bigint generated always as identity primary key,
  side text not null check (side in ('clinic','pharmacy')),
  at timestamptz not null default now(), who text not null default '', site text not null default '', act text not null, detail text not null default '');
create index if not exists activity_recent on public.activity (side, at desc);
create table if not exists public.scan_problems (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(), who text not null default '', screen text not null, problem text not null, sent text not null, build int);
-- Costs: readable and writable by managers only.
create table if not exists public.costs (
  key text primary key, cost numeric(12,2) not null check (cost >= 0),
  updated_at timestamptz not null default now(), updated_by text not null default '');
-- Costs typed in by staff who cannot see costs: staff can add, only managers can read.
create table if not exists public.cost_inbox (
  id bigint generated always as identity primary key,
  key text not null, cost numeric(12,2) not null check (cost >= 0), at timestamptz not null default now(), who text not null default '');

-- ---------- who changed what, kept by the database itself ----------
create table if not exists public.audit (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(), who text not null, tbl text not null, row_id text not null,
  op text not null, before jsonb, after jsonb);

create or replace function public.stamp_and_audit() returns trigger language plpgsql security definer set search_path = public as $$
declare rid text;
begin
  if tg_op <> 'DELETE' then new.updated_at := now(); new.updated_by := public.my_email(); end if;
  rid := case when tg_op = 'DELETE' then to_jsonb(old) ->> tg_argv[0] else to_jsonb(new) ->> tg_argv[0] end;
  insert into public.audit (who, tbl, row_id, op, before, after)
    values (public.my_email(), tg_table_name, coalesce(rid,''), tg_op,
            case when tg_op = 'INSERT' then null else to_jsonb(old) end,
            case when tg_op = 'DELETE' then null else to_jsonb(new) end);
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;

do $$ declare t record; begin
  for t in select * from (values ('cartons','id'),('manifests','id'),('orders','id'),('items','code'),('settings','key'),('costs','key')) as x(tbl,keycol) loop
    execute format('drop trigger if exists stamp_and_audit on public.%I', t.tbl);
    execute format('create trigger stamp_and_audit before insert or update or delete on public.%I for each row execute function public.stamp_and_audit(%L)', t.tbl, t.keycol);
  end loop;
end $$;

create or replace function public.stamp_who() returns trigger language plpgsql security definer set search_path = public as $$
begin new.who := public.my_email(); if new.at is null or new.at > now() then new.at := now(); end if; return new; end $$;   -- the name is always the signed in person; the time may be earlier (an imported backup) but never in the future
do $$ declare t text; begin
  foreach t in array array['activity','scan_problems','cost_inbox'] loop
    execute format('drop trigger if exists stamp_who on public.%I', t);
    execute format('create trigger stamp_who before insert on public.%I for each row execute function public.stamp_who()', t);
  end loop;
end $$;

-- ---------- access rules: switched on for every table before any data goes in ----------
alter table public.staff         enable row level security;
alter table public.cartons       enable row level security;
alter table public.manifests     enable row level security;
alter table public.orders        enable row level security;
alter table public.items         enable row level security;
alter table public.settings      enable row level security;
alter table public.activity      enable row level security;
alter table public.scan_problems enable row level security;
alter table public.costs         enable row level security;
alter table public.cost_inbox    enable row level security;
alter table public.audit         enable row level security;

-- Staff list: every staff member can see it, only managers can change it.
drop policy if exists staff_read on public.staff;      create policy staff_read on public.staff for select to authenticated using (public.is_staff());
drop policy if exists staff_manage on public.staff;    create policy staff_manage on public.staff for all to authenticated using (public.is_manager()) with check (public.is_manager());

-- Working records: any active staff member, at any location. Nothing is ever deleted by staff: a carton is closed out, not removed.
do $$ declare t text; begin
  foreach t in array array['cartons','manifests','orders','items','settings'] loop
    execute format('drop policy if exists %I on public.%I', t||'_read', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.is_staff())', t||'_read', t);
    execute format('drop policy if exists %I on public.%I', t||'_add', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.is_staff())', t||'_add', t);
    execute format('drop policy if exists %I on public.%I', t||'_change', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.is_staff()) with check (public.is_staff())', t||'_change', t);
    execute format('drop policy if exists %I on public.%I', t||'_remove', t);
    execute format('create policy %I on public.%I for delete to authenticated using (public.is_manager())', t||'_remove', t);
  end loop;
end $$;

-- Activity and scan problems: staff can add and read, nobody can change or delete.
drop policy if exists activity_read on public.activity;           create policy activity_read on public.activity for select to authenticated using (public.is_staff());
drop policy if exists activity_add on public.activity;            create policy activity_add on public.activity for insert to authenticated with check (public.is_staff());
drop policy if exists scan_problems_read on public.scan_problems; create policy scan_problems_read on public.scan_problems for select to authenticated using (public.is_staff());
drop policy if exists scan_problems_add on public.scan_problems;  create policy scan_problems_add on public.scan_problems for insert to authenticated with check (public.is_staff());

-- Costs: managers only. Staff can drop a cost in the inbox but cannot read it back.
drop policy if exists costs_manager on public.costs;         create policy costs_manager on public.costs for all to authenticated using (public.is_manager()) with check (public.is_manager());
drop policy if exists cost_inbox_add on public.cost_inbox;   create policy cost_inbox_add on public.cost_inbox for insert to authenticated with check (public.is_staff());
drop policy if exists cost_inbox_read on public.cost_inbox;  create policy cost_inbox_read on public.cost_inbox for select to authenticated using (public.is_manager());
drop policy if exists cost_inbox_clear on public.cost_inbox; create policy cost_inbox_clear on public.cost_inbox for delete to authenticated using (public.is_manager());

-- Audit trail: managers can read it. Nobody can write to it directly; only the triggers above do.
drop policy if exists audit_read on public.audit; create policy audit_read on public.audit for select to authenticated using (public.is_manager());

-- People who are not signed in get nothing at all.
revoke all on all tables in schema public from anon;
revoke execute on function public.is_staff(), public.is_manager(), public.my_email() from anon;
