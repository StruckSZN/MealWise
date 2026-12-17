-- Recipe writes are transactional and keep the recipe + ingredient rows consistent.
-- Tighten membership operations: role changes and invitations will be mediated by vetted RPCs.
drop policy if exists household_members_update_admins on public.household_members;
drop policy if exists household_members_delete_self_or_admin on public.household_members;
create policy household_members_delete_non_owners on public.household_members
 for delete to authenticated
 using (
   role <> 'owner'
   and (
     user_id = auth.uid()
     or public.has_household_role(household_id, array['owner','admin'])
   )
 );
revoke update on public.household_members from authenticated;

create or replace function public.save_recipe(
 p_recipe_id uuid,
 p_household_id uuid,
 p_title text,
 p_description text,
 p_image_url text,
 p_source_url text,
 p_prep_time_minutes integer,
 p_cook_time_minutes integer,
 p_servings numeric,
 p_instructions text,
 p_dietary_tags text[],
 p_ingredients jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
 v_recipe_id uuid;
 v_ingredient jsonb;
 v_name text;
 v_quantity_text text;
 v_quantity numeric;
 v_unit text;
 v_index integer := 0;
begin
 if auth.uid() is null then raise exception 'Authentication is required.'; end if;
 if not public.has_household_role(p_household_id, array['owner','admin','member']) then
   raise exception 'You do not have access to this household.';
 end if;
 if char_length(trim(coalesce(p_title,''))) not between 1 and 160 then raise exception 'Recipe title must be between 1 and 160 characters.'; end if;
 if p_servings is null or p_servings <= 0 or p_servings > 100 then raise exception 'Servings must be greater than 0 and no more than 100.'; end if;
 if p_prep_time_minutes < 0 or p_cook_time_minutes < 0 then raise exception 'Preparation and cook times cannot be negative.'; end if;
 if jsonb_typeof(p_ingredients) <> 'array' or jsonb_array_length(p_ingredients) < 1 or jsonb_array_length(p_ingredients) > 100 then
   raise exception 'A recipe must contain between 1 and 100 ingredients.';
 end if;

 if p_recipe_id is null then
   insert into public.recipes(household_id,created_by,title,description,image_url,source_url,prep_time_minutes,cook_time_minutes,servings,instructions,dietary_tags)
   values(p_household_id,auth.uid(),trim(p_title),nullif(trim(coalesce(p_description,'')),''),nullif(trim(coalesce(p_image_url,'')),''),nullif(trim(coalesce(p_source_url,'')),''),p_prep_time_minutes,p_cook_time_minutes,p_servings,coalesce(p_instructions,''),coalesce(p_dietary_tags,'{}'))
   returning id into v_recipe_id;
 else
   update public.recipes
   set title=trim(p_title),description=nullif(trim(coalesce(p_description,'')),''),image_url=nullif(trim(coalesce(p_image_url,'')),''),source_url=nullif(trim(coalesce(p_source_url,'')),''),prep_time_minutes=p_prep_time_minutes,cook_time_minutes=p_cook_time_minutes,servings=p_servings,instructions=coalesce(p_instructions,''),dietary_tags=coalesce(p_dietary_tags,'{}')
   where id=p_recipe_id and household_id=p_household_id
   returning id into v_recipe_id;
   if v_recipe_id is null then raise exception 'Recipe not found in this household.'; end if;
   delete from public.recipe_ingredients where recipe_id=v_recipe_id;
 end if;

 for v_ingredient in select value from jsonb_array_elements(p_ingredients)
 loop
   v_name:=trim(coalesce(v_ingredient->>'name',''));
   if char_length(v_name) not between 1 and 120 then raise exception 'Ingredient names must be between 1 and 120 characters.'; end if;
   v_quantity_text:=nullif(trim(coalesce(v_ingredient->>'quantity','')),'');
   v_quantity:=null;
   if v_quantity_text is not null then
     if v_quantity_text !~ '^[0-9]+([.][0-9]{1,3})?$' then raise exception 'Ingredient quantity is invalid.'; end if;
     v_quantity:=v_quantity_text::numeric;
     if v_quantity < 0 then raise exception 'Ingredient quantity cannot be negative.'; end if;
   end if;
   v_unit:=nullif(trim(coalesce(v_ingredient->>'unit','')),'');
   insert into public.recipe_ingredients(recipe_id,ingredient_name,quantity,unit,sort_order)
   values(v_recipe_id,v_name,v_quantity,v_unit,coalesce((v_ingredient->>'sort_order')::integer,v_index));
   v_index:=v_index+1;
 end loop;
 return v_recipe_id;
end;
$$;
revoke all on function public.save_recipe(uuid,uuid,text,text,text,text,integer,integer,numeric,text,text[],jsonb) from public;
grant execute on function public.save_recipe(uuid,uuid,text,text,text,text,integer,integer,numeric,text,text[],jsonb) to authenticated;
