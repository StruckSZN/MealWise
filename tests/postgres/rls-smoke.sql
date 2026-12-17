\set ON_ERROR_STOP on

-- Seed Auth users as the database owner. The profile trigger should create profiles.
insert into auth.users(id,email,raw_user_meta_data) values
 ('11111111-1111-4111-8111-111111111111','alpha-owner@mealwise.test','{"display_name":"Alpha Owner"}'::jsonb),
 ('22222222-2222-4222-8222-222222222222','beta-owner@mealwise.test','{"display_name":"Beta Owner"}'::jsonb),
 ('33333333-3333-4333-8333-333333333333','alpha-member@mealwise.test','{"display_name":"Alpha Member"}'::jsonb);

set role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',false);
select public.create_household('Alpha Family') as alpha_household_id \gset alpha_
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
) as alpha_recipe_id \gset alpha_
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
) as alpha_manual_item_id \gset alpha_
select public.generate_shopping_list(:'alpha_household_id'::uuid,date '2026-12-14') as alpha_list_id \gset alpha_

select set_config('test.alpha_household_id', :'alpha_household_id', false);
select set_config('test.alpha_recipe_id', :'alpha_recipe_id', false);
select set_config('test.alpha_list_id', :'alpha_list_id', false);

-- Owner can save shared preferences and insert pantry stock.
select public.save_household_dietary_preferences(
 :'alpha_household_id'::uuid,
 array['Gluten-Free','High-Protein'],
 array['Peanuts','Wheat'],
 array['Olives']
);
insert into public.pantry_items(household_id,created_by,ingredient_name,quantity,unit,storage_location,expires_on)
values(:'alpha_household_id'::uuid,auth.uid(),'Greek yogurt',1,'tub','fridge',date '2026-12-19');

-- Shopping aggregation scales 2-serving recipe quantities to 4 planned servings,
-- keeps different units separate, preserves manual rows, and is idempotent.
select public.generate_shopping_list(:'alpha_household_id'::uuid,date '2026-12-14');

do $$
declare
 v_household uuid := current_setting('test.alpha_household_id')::uuid;
 v_list uuid := current_setting('test.alpha_list_id')::uuid;
 v_qty numeric;
 v_count integer;
begin
 select quantity into v_qty from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='chicken breast' and unit_key='lb';
 if v_qty is distinct from 2::numeric then raise exception 'Expected chicken quantity 2 lb, got %',v_qty; end if;

 select quantity into v_qty from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='rice' and unit_key='cup';
 if v_qty is distinct from 4::numeric then raise exception 'Expected rice quantity 4 cup, got %',v_qty; end if;

 select count(*) into v_count from public.shopping_list_items
  where shopping_list_id=v_list and ingredient_key='tomato';
 if v_count <> 2 then raise exception 'Expected tomato rows to remain separated by unit; got %',v_count; end if;

 if not exists(select 1 from public.shopping_list_items where shopping_list_id=v_list and ingredient_key='eggs' and source='manual' and quantity=12) then
  raise exception 'Manually added item was not preserved during regeneration.';
 end if;

 select count(*) into v_count from public.recipes where household_id=v_household;
 if v_count <> 1 then raise exception 'Expected one household recipe, found %',v_count; end if;

 if not exists(select 1 from public.household_dietary_preferences where household_id=v_household and 'peanuts'=any(allergens) and 'gluten-free'=any(dietary_patterns)) then
  raise exception 'Household dietary preferences were not normalized and saved.';
 end if;
end $$;

-- Create a completely separate household as a second authenticated user.
select set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',false);
select public.create_household('Beta Family') as beta_household_id \gset beta_
select set_config('test.beta_household_id', :'beta_household_id', false);

do $$
declare
 v_alpha uuid := current_setting('test.alpha_household_id')::uuid;
 v_alpha_recipe uuid := current_setting('test.alpha_recipe_id')::uuid;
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
 select count(*) into v_count from public.households where id=v_beta;
 if v_count <> 1 then raise exception 'Beta cannot read its own household.'; end if;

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

-- Add a regular member through the privileged test harness, then verify read/write role boundaries.
reset role;
insert into public.household_members(household_id,user_id,role)
values(:'alpha_household_id'::uuid,'33333333-3333-4333-8333-333333333333','member');

set role authenticated;
select set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',false);

do $$
declare
 v_alpha uuid := current_setting('test.alpha_household_id')::uuid;
 v_owner uuid := '11111111-1111-4111-8111-111111111111';
 v_count integer;
begin
 select count(*) into v_count from public.recipes where household_id=v_alpha;
 if v_count <> 1 then raise exception 'Household member cannot read shared recipes.'; end if;
 select count(*) into v_count from public.profiles where id=v_owner;
 if v_count <> 1 then raise exception 'Household member cannot read another member profile.'; end if;
 select count(*) into v_count from public.household_dietary_preferences where household_id=v_alpha;
 if v_count <> 1 then raise exception 'Household member cannot read shared dietary preferences.'; end if;

 begin
  perform public.save_household_dietary_preferences(v_alpha,array['vegan'],array[]::text[],array[]::text[]);
  raise exception 'Expected regular member to be unable to edit household-wide dietary preferences.';
 exception when raise_exception then
  if sqlerrm not like 'Only household owners and admins%' then raise; end if;
 end;
end $$;

reset role;

do $$
begin
 if has_table_privilege('anon','public.recipes','SELECT') then
  raise exception 'Anonymous role unexpectedly has SELECT access to recipes.';
 end if;
 if has_table_privilege('anon','public.pantry_items','SELECT') then
  raise exception 'Anonymous role unexpectedly has SELECT access to pantry.';
 end if;
end $$;

\echo 'MealWise PostgreSQL migration and RLS smoke tests passed.'
