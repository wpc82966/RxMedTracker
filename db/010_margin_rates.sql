-- Part B and Part D payment summaries for the margin screen. Managers with cost access and the admin only, like costs.
-- Applied 1/2/27. The rows themselves are loaded separately and are never kept in this repository.
create table if not exists public.margin_rates (
  key text primary key,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);
alter table public.margin_rates enable row level security;
drop policy if exists margin_rates_manager on public.margin_rates;
create policy margin_rates_manager on public.margin_rates for all to authenticated using (is_manager()) with check (is_manager());
revoke all on public.margin_rates from anon;
grant select, insert, update, delete on public.margin_rates to authenticated;
drop trigger if exists stamp_and_audit on public.margin_rates;
create trigger stamp_and_audit before insert or update or delete on public.margin_rates for each row execute function stamp_and_audit('key');
