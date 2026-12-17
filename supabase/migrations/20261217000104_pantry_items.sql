create table if not exists public.pantry_items (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 created_by uuid not null references public.profiles(id) on delete restrict,
 ingredient_name text not null check(char_length(trim(ingredient_name)) between 1 and 120),
 quantity numeric(12,3) not null default 1 check(quantity>=0),
 unit text,
 storage_location text not null default 'pantry' check(storage_location in ('pantry','fridge','freezer','other')),
 expires_on date,
 notes text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists pantry_items_household_name_idx on public.pantry_items(household_id,lower(ingredient_name));
create index if not exists pantry_items_household_expiry_idx on public.pantry_items(household_id,expires_on) where expires_on is not null;
drop trigger if exists pantry_items_set_updated_at on public.pantry_items;
create trigger pantry_items_set_updated_at before update on public.pantry_items for each row execute procedure public.set_updated_at();
alter table public.pantry_items enable row level security;
drop policy if exists pantry_select_household on public.pantry_items;
create policy pantry_select_household on public.pantry_items for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists pantry_insert_household on public.pantry_items;
create policy pantry_insert_household on public.pantry_items for insert to authenticated with check(created_by=auth.uid() and public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists pantry_update_household on public.pantry_items;
create policy pantry_update_household on public.pantry_items for update to authenticated using(public.has_household_role(household_id,array['owner','admin','member'])) with check(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists pantry_delete_household on public.pantry_items;
create policy pantry_delete_household on public.pantry_items for delete to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
revoke all on table public.pantry_items from anon,authenticated,public;
grant select,insert,update,delete on public.pantry_items to authenticated;
