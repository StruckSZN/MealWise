-- MealWise v2 initial schema. Apply once through Supabase SQL Editor or CLI.
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null default 'MealWise member',
 avatar_url text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.households (
 id uuid primary key default gen_random_uuid(),
 name text not null check(char_length(trim(name)) between 1 and 80),
 created_by uuid not null references public.profiles(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.household_members (
 household_id uuid not null references public.households(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 role text not null default 'member' check(role in ('owner','admin','member')),
 joined_at timestamptz not null default now(),
 primary key(household_id,user_id)
);

-- SECURITY DEFINER avoids recursive RLS evaluation when membership policies inspect membership.
create or replace function public.has_household_role(target_household_id uuid, allowed_roles text[])
returns boolean language sql stable security definer set search_path=public,pg_temp
as $$ select exists(select 1 from public.household_members hm where hm.household_id=target_household_id and hm.user_id=auth.uid() and hm.role=any(allowed_roles)); $$;
revoke all on function public.has_household_role(uuid,text[]) from public;
grant execute on function public.has_household_role(uuid,text[]) to authenticated;

create or replace function public.can_view_profile(target_user_id uuid)
returns boolean language sql stable security definer set search_path=public,pg_temp
as $$ select target_user_id=auth.uid() or exists(
 select 1 from public.household_members mine join public.household_members theirs using(household_id)
 where mine.user_id=auth.uid() and theirs.user_id=target_user_id
); $$;
revoke all on function public.can_view_profile(uuid) from public;
grant execute on function public.can_view_profile(uuid) to authenticated;

-- Atomically create a household and its first owner membership.
create or replace function public.create_household(household_name text)
returns uuid language plpgsql security definer set search_path=public,pg_temp
as $$
declare new_id uuid; current_user_id uuid:=auth.uid(); cleaned text:=trim(coalesce(household_name,''));
begin
 if current_user_id is null then raise exception 'Authentication is required to create a household.'; end if;
 if char_length(cleaned)<1 or char_length(cleaned)>80 then raise exception 'Household names must be between 1 and 80 characters.'; end if;
 insert into public.households(name,created_by) values(cleaned,current_user_id) returning id into new_id;
 insert into public.household_members(household_id,user_id,role) values(new_id,current_user_id,'owner');
 return new_id;
end;
$$;
revoke all on function public.create_household(text) from public;
grant execute on function public.create_household(text) to authenticated;

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path=public,pg_temp
as $$
declare preferred text;
begin
 preferred:=nullif(trim(new.raw_user_meta_data->>'display_name'),'');
 insert into public.profiles(id,display_name) values(new.id,coalesce(preferred,nullif(split_part(coalesce(new.email,''),'@',1),''),'MealWise member')) on conflict(id) do nothing;
 return new;
end;
$$;
drop trigger if exists on_auth_user_created_mealwise on auth.users;
create trigger on_auth_user_created_mealwise after insert on auth.users for each row execute procedure public.handle_new_auth_user();

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path=public,pg_temp
as $$ begin new.updated_at=now(); return new; end; $$;
drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles for each row execute procedure public.set_updated_at();
drop trigger if exists households_set_updated_at on public.households;
create trigger households_set_updated_at before update on public.households for each row execute procedure public.set_updated_at();

create table if not exists public.recipes (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 created_by uuid not null references public.profiles(id) on delete restrict,
 title text not null check(char_length(trim(title)) between 1 and 160),
 description text,
 image_url text,
 source_url text,
 prep_time_minutes integer check(prep_time_minutes is null or prep_time_minutes>=0),
 cook_time_minutes integer check(cook_time_minutes is null or cook_time_minutes>=0),
 servings numeric(7,2) not null default 1 check(servings>0),
 instructions text not null default '',
 dietary_tags text[] not null default '{}',
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(id,household_id)
);
create table if not exists public.recipe_ingredients (
 id uuid primary key default gen_random_uuid(),
 recipe_id uuid not null references public.recipes(id) on delete cascade,
 ingredient_name text not null check(char_length(trim(ingredient_name)) between 1 and 120),
 quantity numeric(12,3) check(quantity is null or quantity>=0),
 unit text,
 notes text,
 is_optional boolean not null default false,
 sort_order integer not null default 0,
 created_at timestamptz not null default now()
);
create table if not exists public.meal_plans (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 name text not null default 'Weekly meal plan',
 week_start_date date not null,
 created_by uuid not null references public.profiles(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(household_id,week_start_date),
 unique(id,household_id)
);
create table if not exists public.meal_plan_items (
 id uuid primary key default gen_random_uuid(),
 meal_plan_id uuid not null,
 household_id uuid not null,
 recipe_id uuid,
 planned_for date not null,
 meal_type text not null check(meal_type in ('breakfast','lunch','dinner','snack')),
 servings numeric(7,2) not null default 1 check(servings>0),
 notes text,
 created_at timestamptz not null default now(),
 foreign key(meal_plan_id,household_id) references public.meal_plans(id,household_id) on delete cascade,
 foreign key(recipe_id,household_id) references public.recipes(id,household_id) on delete set null (recipe_id)
);

create index if not exists recipes_household_title_idx on public.recipes(household_id,lower(title));
create index if not exists recipe_ingredients_recipe_order_idx on public.recipe_ingredients(recipe_id,sort_order);
create index if not exists meal_plans_household_week_idx on public.meal_plans(household_id,week_start_date);
create index if not exists meal_plan_items_household_date_idx on public.meal_plan_items(household_id,planned_for);
drop trigger if exists recipes_set_updated_at on public.recipes;
create trigger recipes_set_updated_at before update on public.recipes for each row execute procedure public.set_updated_at();
drop trigger if exists meal_plans_set_updated_at on public.meal_plans;
create trigger meal_plans_set_updated_at before update on public.meal_plans for each row execute procedure public.set_updated_at();

alter table public.profiles enable row level security;
alter table public.households enable row level security;
alter table public.household_members enable row level security;
alter table public.recipes enable row level security;
alter table public.recipe_ingredients enable row level security;
alter table public.meal_plans enable row level security;
alter table public.meal_plan_items enable row level security;

drop policy if exists profiles_select_related on public.profiles;
create policy profiles_select_related on public.profiles for select to authenticated using(public.can_view_profile(id));
drop policy if exists profiles_update_self on public.profiles;
create policy profiles_update_self on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());

drop policy if exists households_select_members on public.households;
create policy households_select_members on public.households for select to authenticated using(public.has_household_role(id,array['owner','admin','member']));
drop policy if exists households_update_admins on public.households;
create policy households_update_admins on public.households for update to authenticated using(public.has_household_role(id,array['owner','admin'])) with check(public.has_household_role(id,array['owner','admin']));
drop policy if exists households_delete_owner on public.households;
create policy households_delete_owner on public.households for delete to authenticated using(public.has_household_role(id,array['owner']));

drop policy if exists household_members_select on public.household_members;
create policy household_members_select on public.household_members for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists household_members_update_admins on public.household_members;
create policy household_members_update_admins on public.household_members for update to authenticated using(public.has_household_role(household_id,array['owner','admin'])) with check(public.has_household_role(household_id,array['owner','admin']));
drop policy if exists household_members_delete_self_or_admin on public.household_members;
create policy household_members_delete_self_or_admin on public.household_members for delete to authenticated using(user_id=auth.uid() or public.has_household_role(household_id,array['owner','admin']));

drop policy if exists recipes_select_household on public.recipes;
create policy recipes_select_household on public.recipes for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists recipes_insert_household on public.recipes;
create policy recipes_insert_household on public.recipes for insert to authenticated with check(created_by=auth.uid() and public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists recipes_update_household on public.recipes;
create policy recipes_update_household on public.recipes for update to authenticated using(public.has_household_role(household_id,array['owner','admin','member'])) with check(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists recipes_delete_household on public.recipes;
create policy recipes_delete_household on public.recipes for delete to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));

drop policy if exists recipe_ingredients_select on public.recipe_ingredients;
create policy recipe_ingredients_select on public.recipe_ingredients for select to authenticated using(exists(select 1 from public.recipes r where r.id=recipe_id and public.has_household_role(r.household_id,array['owner','admin','member'])));
drop policy if exists recipe_ingredients_insert on public.recipe_ingredients;
create policy recipe_ingredients_insert on public.recipe_ingredients for insert to authenticated with check(exists(select 1 from public.recipes r where r.id=recipe_id and public.has_household_role(r.household_id,array['owner','admin','member'])));
drop policy if exists recipe_ingredients_update on public.recipe_ingredients;
create policy recipe_ingredients_update on public.recipe_ingredients for update to authenticated using(exists(select 1 from public.recipes r where r.id=recipe_id and public.has_household_role(r.household_id,array['owner','admin','member']))) with check(exists(select 1 from public.recipes r where r.id=recipe_id and public.has_household_role(r.household_id,array['owner','admin','member'])));
drop policy if exists recipe_ingredients_delete on public.recipe_ingredients;
create policy recipe_ingredients_delete on public.recipe_ingredients for delete to authenticated using(exists(select 1 from public.recipes r where r.id=recipe_id and public.has_household_role(r.household_id,array['owner','admin','member'])));

drop policy if exists meal_plans_select_household on public.meal_plans;
create policy meal_plans_select_household on public.meal_plans for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plans_insert_household on public.meal_plans;
create policy meal_plans_insert_household on public.meal_plans for insert to authenticated with check(created_by=auth.uid() and public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plans_update_household on public.meal_plans;
create policy meal_plans_update_household on public.meal_plans for update to authenticated using(public.has_household_role(household_id,array['owner','admin','member'])) with check(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plans_delete_household on public.meal_plans;
create policy meal_plans_delete_household on public.meal_plans for delete to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));

drop policy if exists meal_plan_items_select_household on public.meal_plan_items;
create policy meal_plan_items_select_household on public.meal_plan_items for select to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plan_items_insert_household on public.meal_plan_items;
create policy meal_plan_items_insert_household on public.meal_plan_items for insert to authenticated with check(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plan_items_update_household on public.meal_plan_items;
create policy meal_plan_items_update_household on public.meal_plan_items for update to authenticated using(public.has_household_role(household_id,array['owner','admin','member'])) with check(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists meal_plan_items_delete_household on public.meal_plan_items;
create policy meal_plan_items_delete_household on public.meal_plan_items for delete to authenticated using(public.has_household_role(household_id,array['owner','admin','member']));

grant select,update on public.profiles to authenticated;
grant select,update,delete on public.households to authenticated;
grant select,update,delete on public.household_members to authenticated;
grant select,insert,update,delete on public.recipes to authenticated;
grant select,insert,update,delete on public.recipe_ingredients to authenticated;
grant select,insert,update,delete on public.meal_plans to authenticated;
grant select,insert,update,delete on public.meal_plan_items to authenticated;
