create table if not exists public.shopping_lists (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id) on delete cascade,
 name text not null default 'Weekly shopping list',
 week_start_date date not null,
 created_by uuid not null references public.profiles(id) on delete restrict,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(household_id,week_start_date),
 unique(id,household_id)
);
create table if not exists public.shopping_list_items (
 id uuid primary key default gen_random_uuid(),
 shopping_list_id uuid not null,
 household_id uuid not null,
 ingredient_name text not null check(char_length(trim(ingredient_name)) between 1 and 120),
 ingredient_key text generated always as (lower(trim(ingredient_name))) stored,
 quantity numeric(12,3) check(quantity is null or quantity>=0),
 unit text,
 unit_key text generated always as (lower(coalesce(trim(unit),''))) stored,
 is_checked boolean not null default false,
 source text not null default 'manual' check(source in ('manual','meal_plan')),
 notes text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 foreign key(shopping_list_id,household_id) references public.shopping_lists(id,household_id) on delete cascade,
 unique(shopping_list_id,ingredient_key,unit_key)
);
create index if not exists shopping_lists_household_week_idx on public.shopping_lists(household_id,week_start_date);
create index if not exists shopping_list_items_household_checked_idx on public.shopping_list_items(household_id,is_checked);
drop trigger if exists shopping_lists_set_updated_at on public.shopping_lists;
create trigger shopping_lists_set_updated_at before update on public.shopping_lists for each row execute procedure public.set_updated_at();
drop trigger if exists shopping_list_items_set_updated_at on public.shopping_list_items;
create trigger shopping_list_items_set_updated_at before update on public.shopping_list_items for each row execute procedure public.set_updated_at();

alter table public.shopping_lists enable row level security;
alter table public.shopping_list_items enable row level security;
drop policy if exists shopping_lists_select_household on public.shopping_lists;
create policy shopping_lists_select_household on public.shopping_lists for select to authenticated
 using(public.has_household_role(household_id,array['owner','admin','member']));
drop policy if exists shopping_list_items_select_household on public.shopping_list_items;
create policy shopping_list_items_select_household on public.shopping_list_items for select to authenticated
 using(public.has_household_role(household_id,array['owner','admin','member']));

revoke all on table public.shopping_lists,public.shopping_list_items from anon,authenticated,public;
grant select on public.shopping_lists,public.shopping_list_items to authenticated;

create or replace function public.generate_shopping_list(p_household_id uuid,p_week_start_date date)
returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_list_id uuid;
 v_row record;
 v_keys text[]:=array[]::text[];
begin
 if auth.uid() is null then raise exception 'Authentication is required.'; end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then
   raise exception 'You do not have access to this household.';
 end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then
   raise exception 'A shopping list week must start on Monday.';
 end if;

 insert into public.shopping_lists(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly shopping list',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_list_id;

 for v_row in
   select
     lower(trim(ri.ingredient_name)) as ingredient_key,
     min(trim(ri.ingredient_name)) as ingredient_name,
     lower(coalesce(nullif(trim(ri.unit),''),'')) as unit_key,
     min(nullif(trim(ri.unit),'')) as unit,
     case
       when bool_or(ri.quantity is null) then null
       else sum(ri.quantity * mpi.servings / nullif(r.servings,0))
     end as quantity
   from public.meal_plans mp
   join public.meal_plan_items mpi
     on mpi.meal_plan_id=mp.id and mpi.household_id=mp.household_id
   join public.recipes r
     on r.id=mpi.recipe_id and r.household_id=mpi.household_id
   join public.recipe_ingredients ri on ri.recipe_id=r.id
   where mp.household_id=p_household_id
     and mp.week_start_date=p_week_start_date
   group by lower(trim(ri.ingredient_name)),lower(coalesce(nullif(trim(ri.unit),''),''))
 loop
   v_keys:=array_append(v_keys,v_row.ingredient_key||chr(31)||v_row.unit_key);
   insert into public.shopping_list_items(shopping_list_id,household_id,ingredient_name,quantity,unit,source)
   values(v_list_id,p_household_id,v_row.ingredient_name,v_row.quantity,v_row.unit,'meal_plan')
   on conflict(shopping_list_id,ingredient_key,unit_key)
   do update set ingredient_name=excluded.ingredient_name,quantity=excluded.quantity,unit=excluded.unit,source='meal_plan',updated_at=now();
 end loop;

 delete from public.shopping_list_items sli
 where sli.shopping_list_id=v_list_id
   and sli.source='meal_plan'
   and not ((sli.ingredient_key||chr(31)||sli.unit_key)=any(v_keys));

 return v_list_id;
end;
$$;
revoke all on function public.generate_shopping_list(uuid,date) from public;
grant execute on function public.generate_shopping_list(uuid,date) to authenticated;

create or replace function public.add_manual_shopping_item(
 p_household_id uuid,
 p_week_start_date date,
 p_ingredient_name text,
 p_quantity numeric,
 p_unit text
)
returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare v_list_id uuid; v_item_id uuid; v_name text:=trim(coalesce(p_ingredient_name,''));
begin
 if auth.uid() is null then raise exception 'Authentication is required.'; end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then raise exception 'You do not have access to this household.'; end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then raise exception 'A shopping list week must start on Monday.'; end if;
 if char_length(v_name) not between 1 and 120 then raise exception 'Item names must be between 1 and 120 characters.'; end if;
 if p_quantity is not null and p_quantity<0 then raise exception 'Quantity cannot be negative.'; end if;
 insert into public.shopping_lists(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly shopping list',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_list_id;
 insert into public.shopping_list_items(shopping_list_id,household_id,ingredient_name,quantity,unit,source,is_checked)
 values(v_list_id,p_household_id,v_name,p_quantity,nullif(trim(coalesce(p_unit,'')),''),'manual',false)
 on conflict(shopping_list_id,ingredient_key,unit_key)
 do update set ingredient_name=excluded.ingredient_name,quantity=excluded.quantity,unit=excluded.unit,source='manual',is_checked=false,updated_at=now()
 returning id into v_item_id;
 return v_item_id;
end;
$$;
revoke all on function public.add_manual_shopping_item(uuid,date,text,numeric,text) from public;
grant execute on function public.add_manual_shopping_item(uuid,date,text,numeric,text) to authenticated;

create or replace function public.set_shopping_item_checked(p_household_id uuid,p_item_id uuid,p_is_checked boolean)
returns void
language plpgsql
security definer
set search_path=public,pg_temp
as $$
begin
 if auth.uid() is null or not public.has_household_role(p_household_id,array['owner','admin','member']) then raise exception 'You do not have access to this household.'; end if;
 update public.shopping_list_items set is_checked=p_is_checked where id=p_item_id and household_id=p_household_id;
 if not found then raise exception 'Shopping list item not found.'; end if;
end;
$$;
revoke all on function public.set_shopping_item_checked(uuid,uuid,boolean) from public;
grant execute on function public.set_shopping_item_checked(uuid,uuid,boolean) to authenticated;

create or replace function public.delete_shopping_item(p_household_id uuid,p_item_id uuid)
returns void
language plpgsql
security definer
set search_path=public,pg_temp
as $$
begin
 if auth.uid() is null or not public.has_household_role(p_household_id,array['owner','admin','member']) then raise exception 'You do not have access to this household.'; end if;
 delete from public.shopping_list_items where id=p_item_id and household_id=p_household_id;
 if not found then raise exception 'Shopping list item not found.'; end if;
end;
$$;
revoke all on function public.delete_shopping_item(uuid,uuid) from public;
grant execute on function public.delete_shopping_item(uuid,uuid) to authenticated;
