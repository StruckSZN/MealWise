-- Rules-based weekly fill. The browser sends candidate slots only; the database
-- revalidates every recipe against household tags and recorded ingredient exclusions.
create or replace function public.recipe_is_household_compatible(
 p_household_id uuid,
 p_recipe_id uuid
)
returns boolean
language plpgsql
stable
security definer
set search_path=public,pg_temp
as $$
declare
 v_patterns text[] := '{}'::text[];
 v_exclusions text[] := '{}'::text[];
 v_tags text[] := '{}'::text[];
 v_ingredient record;
 v_term text;
 v_ingredient_normalized text;
 v_term_normalized text;
 v_term_singular text;
 v_term_plural text;
 v_ingredient_count integer := 0;
begin
 select coalesce(dietary_patterns,'{}'::text[]),
        coalesce(allergens,'{}'::text[]) || coalesce(disliked_ingredients,'{}'::text[])
 into v_patterns,v_exclusions
 from public.household_dietary_preferences
 where household_id=p_household_id;

 select coalesce(dietary_tags,'{}'::text[])
 into v_tags
 from public.recipes
 where id=p_recipe_id and household_id=p_household_id;

 if not found then
  return false;
 end if;

 -- Every selected household pattern must be explicitly tagged on the recipe.
 if exists(
  select 1
  from unnest(v_patterns) as required(pattern)
  where not exists(
   select 1 from unnest(v_tags) as recipe_tag(tag)
   where lower(trim(recipe_tag.tag))=lower(trim(required.pattern))
  )
 ) then
  return false;
 end if;

 -- If the household has text exclusions, a recipe without structured ingredient
 -- rows is ineligible. Wording is matched as normalized whole phrases only.
 if cardinality(v_exclusions)>0 then
  select count(*) into v_ingredient_count
  from public.recipe_ingredients
  where recipe_id=p_recipe_id;

  if v_ingredient_count=0 then
   return false;
  end if;

  for v_ingredient in
   select ingredient_name from public.recipe_ingredients where recipe_id=p_recipe_id
  loop
   v_ingredient_normalized:=trim(regexp_replace(lower(v_ingredient.ingredient_name),'[^a-z0-9]+',' ','g'));
   foreach v_term in array v_exclusions
   loop
    v_term_normalized:=trim(regexp_replace(lower(v_term),'[^a-z0-9]+',' ','g'));
    v_term_singular:=regexp_replace(v_term_normalized,'s
     return false;
    end if;
   end loop;
  end loop;
 end if;

 return true;
end;
$$;

-- The helper is private: only vetted SECURITY DEFINER RPCs may use it.
revoke all on function public.recipe_is_household_compatible(uuid,uuid) from public,anon,authenticated;

create or replace function public.set_meal_plan_item(
 p_household_id uuid,
 p_week_start_date date,
 p_planned_for date,
 p_meal_type text,
 p_recipe_id uuid,
 p_servings numeric
)
returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_plan_id uuid;
 v_item_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication is required.'; end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then
  raise exception 'You do not have access to this household.';
 end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then
  raise exception 'A meal plan week must start on Monday.';
 end if;
 if p_planned_for is null or p_planned_for<p_week_start_date or p_planned_for>=p_week_start_date+7 then
  raise exception 'The meal date must fall inside the selected week.';
 end if;
 if p_meal_type not in ('breakfast','lunch','dinner','snack') then
  raise exception 'Meal type is invalid.';
 end if;

 if p_recipe_id is null then
  select id into v_plan_id from public.meal_plans
  where household_id=p_household_id and week_start_date=p_week_start_date;
  if v_plan_id is not null then
   delete from public.meal_plan_items
   where meal_plan_id=v_plan_id and planned_for=p_planned_for and meal_type=p_meal_type;
  end if;
  return null;
 end if;

 if p_servings is null or p_servings<=0 or p_servings>100 then
  raise exception 'Servings must be greater than 0 and no more than 100.';
 end if;
 if not public.recipe_is_household_compatible(p_household_id,p_recipe_id) then
  raise exception 'Recipe conflicts with household dietary rules or has incomplete ingredient data.';
 end if;

 insert into public.meal_plans(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly meal plan',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_plan_id;

 insert into public.meal_plan_items(meal_plan_id,household_id,recipe_id,planned_for,meal_type,servings)
 values(v_plan_id,p_household_id,p_recipe_id,p_planned_for,p_meal_type,p_servings)
 on conflict(meal_plan_id,planned_for,meal_type)
 do update set recipe_id=excluded.recipe_id,servings=excluded.servings
 returning id into v_item_id;

 return v_item_id;
end;
$$;
revoke all on function public.set_meal_plan_item(uuid,date,date,text,uuid,numeric) from public;
grant execute on function public.set_meal_plan_item(uuid,date,date,text,uuid,numeric) to authenticated;

-- Atomic fill for currently empty slots. Existing slots are never overwritten.
create or replace function public.fill_open_meal_slots(
 p_household_id uuid,
 p_week_start_date date,
 p_entries jsonb
)
returns integer
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_plan_id uuid;
 v_entry jsonb;
 v_date date;
 v_type text;
 v_recipe_id uuid;
 v_servings numeric;
 v_inserted integer:=0;
 v_rows integer;
begin
 if auth.uid() is null then
  raise exception 'Authentication is required.';
 end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then
  raise exception 'You do not have access to this household.';
 end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then
  raise exception 'A meal plan week must start on Monday.';
 end if;
 if p_entries is null or jsonb_typeof(p_entries)<>'array'
    or jsonb_array_length(p_entries)<1 or jsonb_array_length(p_entries)>21 then
  raise exception 'Provide between 1 and 21 meal slots.';
 end if;

 insert into public.meal_plans(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly meal plan',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_plan_id;

 for v_entry in select value from jsonb_array_elements(p_entries)
 loop
  if jsonb_typeof(v_entry)<>'object' then
   raise exception 'Each generated meal slot must be an object.';
  end if;
  v_date:=nullif(v_entry->>'planned_for','')::date;
  v_type:=v_entry->>'meal_type';
  v_recipe_id:=nullif(v_entry->>'recipe_id','')::uuid;
  v_servings:=coalesce(nullif(v_entry->>'servings','')::numeric,2);

  if v_date is null or v_date<p_week_start_date or v_date>=p_week_start_date+7 then
   raise exception 'A generated meal date must fall inside the selected week.';
  end if;
  if v_type not in ('breakfast','lunch','dinner') then
   raise exception 'Generated meal type is invalid.';
  end if;
  if v_recipe_id is null or v_servings<=0 or v_servings>100 then
   raise exception 'Generated recipe and servings are invalid.';
  end if;
  if not public.recipe_is_household_compatible(p_household_id,v_recipe_id) then
   raise exception 'Recipe conflicts with household dietary rules or has incomplete ingredient data.';
  end if;

  insert into public.meal_plan_items(meal_plan_id,household_id,recipe_id,planned_for,meal_type,servings)
  values(v_plan_id,p_household_id,v_recipe_id,v_date,v_type,v_servings)
  on conflict(meal_plan_id,planned_for,meal_type) do nothing;
  get diagnostics v_rows=row_count;
  v_inserted:=v_inserted+v_rows;
 end loop;

 return v_inserted;
end;
$$;
revoke all on function public.fill_open_meal_slots(uuid,date,jsonb) from public,anon;
grant execute on function public.fill_open_meal_slots(uuid,date,jsonb) to authenticated;
,'');
    v_term_plural:=v_term_normalized||'s';
    if v_term_normalized<>'' and (
      position(' '||v_term_normalized||' ' in ' '||v_ingredient_normalized||' ')>0
      or position(' '||v_term_singular||' ' in ' '||v_ingredient_normalized||' ')>0
      or position(' '||v_term_plural||' ' in ' '||v_ingredient_normalized||' ')>0
    ) then
     return false;
    end if;
   end loop;
  end loop;
 end if;

 return true;
end;
$$;

-- The helper is private: only vetted SECURITY DEFINER RPCs may use it.
revoke all on function public.recipe_is_household_compatible(uuid,uuid) from public,anon,authenticated;

create or replace function public.set_meal_plan_item(
 p_household_id uuid,
 p_week_start_date date,
 p_planned_for date,
 p_meal_type text,
 p_recipe_id uuid,
 p_servings numeric
)
returns uuid
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_plan_id uuid;
 v_item_id uuid;
begin
 if auth.uid() is null then raise exception 'Authentication is required.'; end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then
  raise exception 'You do not have access to this household.';
 end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then
  raise exception 'A meal plan week must start on Monday.';
 end if;
 if p_planned_for is null or p_planned_for<p_week_start_date or p_planned_for>=p_week_start_date+7 then
  raise exception 'The meal date must fall inside the selected week.';
 end if;
 if p_meal_type not in ('breakfast','lunch','dinner','snack') then
  raise exception 'Meal type is invalid.';
 end if;

 if p_recipe_id is null then
  select id into v_plan_id from public.meal_plans
  where household_id=p_household_id and week_start_date=p_week_start_date;
  if v_plan_id is not null then
   delete from public.meal_plan_items
   where meal_plan_id=v_plan_id and planned_for=p_planned_for and meal_type=p_meal_type;
  end if;
  return null;
 end if;

 if p_servings is null or p_servings<=0 or p_servings>100 then
  raise exception 'Servings must be greater than 0 and no more than 100.';
 end if;
 if not public.recipe_is_household_compatible(p_household_id,p_recipe_id) then
  raise exception 'Recipe conflicts with household dietary rules or has incomplete ingredient data.';
 end if;

 insert into public.meal_plans(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly meal plan',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_plan_id;

 insert into public.meal_plan_items(meal_plan_id,household_id,recipe_id,planned_for,meal_type,servings)
 values(v_plan_id,p_household_id,p_recipe_id,p_planned_for,p_meal_type,p_servings)
 on conflict(meal_plan_id,planned_for,meal_type)
 do update set recipe_id=excluded.recipe_id,servings=excluded.servings
 returning id into v_item_id;

 return v_item_id;
end;
$$;
revoke all on function public.set_meal_plan_item(uuid,date,date,text,uuid,numeric) from public;
grant execute on function public.set_meal_plan_item(uuid,date,date,text,uuid,numeric) to authenticated;

-- Atomic fill for currently empty slots. Existing slots are never overwritten.
create or replace function public.fill_open_meal_slots(
 p_household_id uuid,
 p_week_start_date date,
 p_entries jsonb
)
returns integer
language plpgsql
security definer
set search_path=public,pg_temp
as $$
declare
 v_plan_id uuid;
 v_entry jsonb;
 v_date date;
 v_type text;
 v_recipe_id uuid;
 v_servings numeric;
 v_inserted integer:=0;
 v_rows integer;
begin
 if auth.uid() is null then
  raise exception 'Authentication is required.';
 end if;
 if not public.has_household_role(p_household_id,array['owner','admin','member']) then
  raise exception 'You do not have access to this household.';
 end if;
 if p_week_start_date is null or extract(isodow from p_week_start_date)<>1 then
  raise exception 'A meal plan week must start on Monday.';
 end if;
 if p_entries is null or jsonb_typeof(p_entries)<>'array'
    or jsonb_array_length(p_entries)<1 or jsonb_array_length(p_entries)>21 then
  raise exception 'Provide between 1 and 21 meal slots.';
 end if;

 insert into public.meal_plans(household_id,name,week_start_date,created_by)
 values(p_household_id,'Weekly meal plan',p_week_start_date,auth.uid())
 on conflict(household_id,week_start_date) do update set updated_at=now()
 returning id into v_plan_id;

 for v_entry in select value from jsonb_array_elements(p_entries)
 loop
  if jsonb_typeof(v_entry)<>'object' then
   raise exception 'Each generated meal slot must be an object.';
  end if;
  v_date:=nullif(v_entry->>'planned_for','')::date;
  v_type:=v_entry->>'meal_type';
  v_recipe_id:=nullif(v_entry->>'recipe_id','')::uuid;
  v_servings:=coalesce(nullif(v_entry->>'servings','')::numeric,2);

  if v_date is null or v_date<p_week_start_date or v_date>=p_week_start_date+7 then
   raise exception 'A generated meal date must fall inside the selected week.';
  end if;
  if v_type not in ('breakfast','lunch','dinner') then
   raise exception 'Generated meal type is invalid.';
  end if;
  if v_recipe_id is null or v_servings<=0 or v_servings>100 then
   raise exception 'Generated recipe and servings are invalid.';
  end if;
  if not public.recipe_is_household_compatible(p_household_id,v_recipe_id) then
   raise exception 'Recipe conflicts with household dietary rules or has incomplete ingredient data.';
  end if;

  insert into public.meal_plan_items(meal_plan_id,household_id,recipe_id,planned_for,meal_type,servings)
  values(v_plan_id,p_household_id,v_recipe_id,v_date,v_type,v_servings)
  on conflict(meal_plan_id,planned_for,meal_type) do nothing;
  get diagnostics v_rows=row_count;
  v_inserted:=v_inserted+v_rows;
 end loop;

 return v_inserted;
end;
$$;
revoke all on function public.fill_open_meal_slots(uuid,date,jsonb) from public,anon;
grant execute on function public.fill_open_meal_slots(uuid,date,jsonb) to authenticated;
