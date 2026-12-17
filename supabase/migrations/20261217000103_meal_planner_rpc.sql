-- Weekly meal slots are unique per household plan, date and meal type.
create unique index if not exists meal_plan_items_slot_uidx
 on public.meal_plan_items(meal_plan_id,planned_for,meal_type);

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
 if p_meal_type not in ('breakfast','lunch','dinner','snack') then raise exception 'Meal type is invalid.'; end if;
 if p_recipe_id is null then
   select id into v_plan_id from public.meal_plans
    where household_id=p_household_id and week_start_date=p_week_start_date;
   if v_plan_id is not null then
     delete from public.meal_plan_items
      where meal_plan_id=v_plan_id and planned_for=p_planned_for and meal_type=p_meal_type;
   end if;
   return null;
 end if;
 if p_servings is null or p_servings<=0 or p_servings>100 then raise exception 'Servings must be greater than 0 and no more than 100.'; end if;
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
