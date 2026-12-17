\set ON_ERROR_STOP on

-- Seed Auth users as the database owner. The profile trigger should create profiles.
insert into auth.users(id,email,email_confirmed_at,raw_user_meta_data) values
 ('11111111-1111-4111-8111-111111111111','alpha-owner@mealwise.test',now(),'{"display_name":"Alpha Owner"}'::jsonb),
 ('22222222-2222-4222-8222-222222222222','beta-owner@mealwise.test',now(),'{"display_name":"Beta Owner"}'::jsonb),
 ('33333333-3333-4333-8333-333333333333','alpha-member@mealwise.test',now(),'{"display_name":"Alpha Member"}'::jsonb);

set role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select public.create_household('Alpha Family') as alpha_household_id \gset
select public.create_household_invitation(:'alpha_household_id'::uuid,'alpha-member@mealwise.test') as alpha_invite_token \gset
select public.save_recipe(
 null,
 :'alpha_household_id'::uuid,
 'Chicken and rice bowl',
 'A test recipe for household-level RLS and shopping calculations.',
 null,
 null,
 15,
 20,
 2,
 'Cook chicken thoroughly and serve with rice.',
 array['high-protein']::text[],
 '[
   {"name":"Chicken breast","quantity":"1","unit":"lb","sort_order":0},
   {"name":"Rice","quantity":"2","unit":"cup","sort_order":1},
   {"name":"Tomato","quantity":"100","unit":"g","sort_order":2},
   {"name":"tomato","quantity":"1","unit":"cup","sort_order":3}
 ]'::jsonb
) as alpha_recipe_id \gset
select public.set_meal_plan_item(
 :'alpha_household_id'::uuid,
 date '2026-12-14',
 date '2026-12-14',
 'dinner',
 :'alpha_recipe_id'::uuid,
 4
);
select public.add_manual_shopping_item(
 :'alpha_household_id'::uuid,
 date '2026-12-14',
 'Eggs',
 12,
 'each'
) as alpha_manual_item_id \gset
select public.generate_shopping_list(:'alpha_household_id'::uuid,date '2026-12-14') as alpha_list_id \gset

select set_config('test.alpha_household_id', :'alpha_household_id', false);
select set_config('test.alpha_recipe_id', :'alpha_recipe_id', false);
select set_config('test.alpha_list_id', :'alpha_list_id', false);

select public.save_household_dietary_preferences(
 :'alpha_household_id'::uuid,
 array['Gluten-Free','High-Protein'],
 array['Peanuts','Wheat'],
 array['Olives']
);

-- Recipe candidates include one compatible recipe and one with a recorded allergen.
select public.save_recipe(
 null, :'alpha_household_id'::uuid, 'Gluten-free chicken bowl', 'Compatible test recipe.',
 null, null, 10, 15, 2, 'Cook chicken and serve with rice.',
 array['gluten-free','high-protein']::text[],
 '[{"name":"Chicken breast","quantity":"1","unit":"lb"},{"name":"Rice","quantity":"2","unit":"cup"}]'::jsonb
) as safe_recipe_id \gset
select public.save_recipe(
 null, :'alpha_household_id'::uuid, 'Peanut noodle bowl', 'Incompatible test recipe.',
 null, null, 10, 15, 2, 'Cook noodles and stir through peanut butter.',
 array['gluten-free','high-protein']::text[],
 '[{"name":"Rice noodles","quantity":"200","unit":"g"},{"name":"Peanuts","quantity":"2","unit":"tbsp"}]'::jsonb
) as unsafe_recipe_id \gset
select set_config('test.safe_recipe_id', :'safe_recipe_id', false);
select set_config('test.unsafe_recipe_id', :'unsafe_recipe_id', false);

-- Fill two open slots in one transaction; the compatible recipe must pass.
select public.fill_open_meal_slots(
 :'alpha_household_id'::uuid,
 date '2026-12-14',
 jsonb_build_array(
  jsonb_build_object('planned_for','2026-12-15','meal_type','breakfast','recipe_id',:'safe_recipe_id','servings',2),
  jsonb_build_object('planned_for','2026-12-16','meal_type','lunch','recipe_id',:'safe_recipe_id','servings',2)
 )
) as generated_count \gset
select set_config('test.generated_count', :'generated_count', false);

-- Existing meal slots are not overwritten by the generator.
select public.fill_open_meal_slots(
 :'alpha_household_id'::uuid,
 date '2026-12-14',
 jsonb_build_array(
  jsonb_build_object('planned_for','2026-12-14','meal_type','dinner','recipe_id',:'safe_recipe_id','servings',2)
 )
) as existing_slot_count \gset
select set_config('test.existing_slot_count', :'existing_slot_count', false);

do $$$
declare
 v_household uuid:=current_setting('test.alpha_household_id')::uuid;
 v_list uuid:=current_setting('test.alpha_list_id')::uuid;
 v_count integer;
 v_recipe uuid;
begin
 if current_setting('test.generated_count')::integer<>2 then
  raise exception 'Expected generator to fill two open slots.';
 end if;
 if current_setting('test.existing_slot_count')::integer<>0 then
  raise exception 'Generator must not overwrite a populated slot.';
 end if;
 select recipe_id into v_recipe from public.meal_plan_items mpi
 join public.meal_plans mp on mp.id=mpi.meal_plan_id
 where mp.household_id=v_household and mpi.planned_for=date '2026-12-14' and mpi.meal_type='dinner';
 if v_recipe is distinct from current_setting('test.alpha_recipe_id')::uuid then
  raise exception 'Generator overwrote an existing meal.';
 end if;
 select count(*) into v_count from public.meal_plan_items mpi
 join public.meal_plans mp on mp.id=mpi.meal_plan_id
 where mp.household_id=v_household and mpi.planned_for in (date '2026-12-15',date '2026-12-16')
  and mpi.recipe_id=current_setting('test.safe_recipe_id')::uuid;
 if v_count<>2 then raise exception 'Generated safe recipe slots are missing.'; end if;
end $$;

-- A recipe containing a saved allergen is rejected by both manual planning and atomic fill.
do $$$
declare
 v_household uuid:=current_setting('test.alpha_household_id')::uuid;
 v_unsafe uuid:=current_setting('test.unsafe_recipe_id')::uuid;
 v_safe uuid:=current_setting('test.safe_recipe_id')::uuid;
begin
 begin
  perform public.set_meal_plan_item(v_household,date '2026-12-14',date '2026-12-17','dinner',v_unsafe,2);
  raise exception 'Expected manual meal assignment to reject a recipe with a saved allergen.';
 exception when raise_exception then
  if sqlerrm not like 'Recipe conflicts with household dietary rules%' then raise; end if;
 end;

 begin
  perform public.fill_open_meal_slots(
   v_household,date '2026-12-14',
   jsonb_build_array(
    jsonb_build_object('planned_for','2026-12-17','meal_type','breakfast','recipe_id',v_safe,'servings',2),
    jsonb_build_object('planned_for','2026-12-17','meal_type','lunch','recipe_id',v_unsafe,'servings',2)
   )
  );
  raise exception 'Expected atomic fill to reject an incompatible recipe.';
 exception when raise_exception then
  if sqlerrm not like 'Recipe conflicts with household dietary rules%' then raise; end if;
 end;

 if exists(select 1 from public.meal_plan_items mpi join public.meal_plans mp on mp.id=mpi.meal_plan_id
   where mp.household_id=v_household and mpi.planned_for=date '2026-12-17'
    and mpi.meal_type in ('breakfast','lunch')) then
  raise exception 'Atomic fill left partial entries after rejecting an incompatible recipe.';
 end if;
end $$;
insert into public.pantry_items(household_id,created_by,ingredient_name,quantity,unit,storage_location,expires_on)
values(:'alpha_household_id'::uuid,auth.uid(),'Greek yogurt',1,'tub','fridge',date '2026-12-19');
select public.generate_shopping_list(:'alpha_household_id'::uuid,date '2026-12-14');

do $$$
declare
 v_household uuid := current_setting('test.alpha_household_id')::uuid;
 v_list uuid := current_setting('test.alpha_list_id')::uuid;
 v_qty numeric;
 v_count integer;
begin
 select quantity into v_qty from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='chicken breast' and unit_key='lb';
 if v_qty is distinct from 4::numeric then raise exception 'Expected combined chicken quantity 4 lb, got %',v_qty; end if;
 select quantity into v_qty from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='rice' and unit_key='cup';
 if v_qty is distinct from 8::numeric then raise exception 'Expected combined rice quantity 8 cup, got %',v_qty; end if;
 select count(*) into v_count from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='tomato';
 if v_count <> 2 then raise exception 'Expected tomato rows to remain separated by unit; got %',v_count; end if;
 if not exists(select 1 from public.shopping_list_items where shopping_list_id=v_list and ingredient_key='eggs' and source='manual' and quantity=12) then
  raise exception 'Manually added item was not preserved during regeneration.';
 end if;
 select count(*) into v_count from public.recipes where household_id=v_household;
 if v_count <> 3 then raise exception 'Expected three household recipes, found %',v_count; end if;
 if not exists(select 1 from public.household_dietary_preferences where household_id=v_household and 'peanuts'=any(allergens) and 'gluten-free'=any(dietary_patterns)) then
  raise exception 'Household dietary preferences were not normalized and saved.';
 end if;
end $$;

select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',false);
select public.create_household('Beta Family') as beta_household_id \gset
select set_config('test.beta_household_id', :'beta_household_id', false);

-- The database must reject a second household even if a client calls the RPC directly.
do $$$
begin
 begin
  perform public.create_household('Beta Second Household');
  raise exception 'Expected a second household creation to be rejected.';
 exception when raise_exception then
  if sqlerrm not like 'This account already belongs to a household%' then raise; end if;
 end;
end $$;

do $$$
declare
 v_alpha uuid := current_setting('test.alpha_household_id')::uuid;
 v_beta uuid := current_setting('test.beta_household_id')::uuid;
 v_count integer;
begin
 select count(*) into v_count from public.households where id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha household.'; end if;
 select count(*) into v_count from public.recipes where household_id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha recipes.'; end if;
 select count(*) into v_count from public.household_dietary_preferences where household_id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha dietary preferences.'; end if;
 select count(*) into v_count from public.pantry_items where household_id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha pantry.'; end if;
 select count(*) into v_count from public.shopping_lists where household_id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha shopping lists.'; end if;
 select count(*) into v_count from public.household_invitations where household_id=v_alpha;
 if v_count <> 0 then raise exception 'Cross-household leak: Beta can read Alpha invitations.'; end if;
 select count(*) into v_count from public.households where id=v_beta;
 if v_count <> 1 then raise exception 'Beta cannot read its own household.'; end if;
 begin
  perform public.create_household_invitation(v_alpha,'outsider@mealwise.test');
  raise exception 'Expected cross-household invitation creation to fail.';
 exception when raise_exception then
  if sqlerrm not like 'Only household owners and admins%' then raise; end if;
 end;
 begin
  perform public.save_recipe(null,v_alpha,'Unauthorized recipe',null,null,null,0,0,1,'No',array[]::text[],'[{"name":"Rice","quantity":"1","unit":"cup"}]'::jsonb);
  raise exception 'Expected cross-household recipe write to fail.';
 exception when raise_exception then
  if sqlerrm not like 'You do not have access to this household.%' then raise; end if;
 end;
 begin
  perform public.add_manual_shopping_item(v_alpha,date '2026-12-14','Unauthorized item',1,'each');
  raise exception 'Expected cross-household shopping write to fail.';
 exception when raise_exception then
  if sqlerrm not like 'You do not have access to this household.%' then raise; end if;
 end;
 begin
  insert into public.pantry_items(household_id,created_by,ingredient_name,quantity)
  values(v_alpha,auth.uid(),'Unauthorized pantry item',1);
  raise exception 'Expected cross-household pantry insert to fail.';
 exception when insufficient_privilege then
  null;
 end;
end $$;

select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',false);
select public.accept_household_invitation(:'alpha_invite_token');
do $$
begin
 begin
  perform public.create_household('Alpha Member Second Household');
  raise exception 'Expected an invited member to be blocked from creating another household.';
 exception when raise_exception then
  if sqlerrm not like 'This account already belongs to a household%' then raise; end if;
 end;
end $$;
do $$
declare v_alpha uuid:=current_setting('test.alpha_household_id')::uuid;
begin
 if not exists(select 1 from public.household_members where household_id=v_alpha and user_id=auth.uid() and role='member') then
  raise exception 'Invitation acceptance did not create the expected household membership.';
 end if;
 if not exists(select 1 from public.recipes where household_id=v_alpha) then
  raise exception 'New household member cannot read shared recipes.';
 end if;
end $$;

reset role;
do $$$
begin
 if has_table_privilege('anon','public.recipes','SELECT') then
  raise exception 'Anonymous role unexpectedly has SELECT access to recipes.';
 end if;
 if has_table_privilege('anon','public.pantry_items','SELECT') then
  raise exception 'Anonymous role unexpectedly has SELECT access to pantry.';
 end if;
 if has_table_privilege('anon','public.household_invitations','SELECT') then
  raise exception 'Anonymous role unexpectedly has SELECT access to invitations.';
 end if;
 if has_table_privilege('authenticated','public.household_members','INSERT') then
  raise exception 'Authenticated clients must not insert household memberships directly.';
 end if;
 if has_table_privilege('authenticated','public.household_members','UPDATE') then
  raise exception 'Authenticated clients must not modify membership roles directly.';
 end if;
 if has_table_privilege('authenticated','public.household_members','DELETE') then
  raise exception 'Authenticated clients must not remove memberships directly.';
 end if;
end $$;

\echo 'MealWise PostgreSQL migration and RLS smoke tests passed.'
