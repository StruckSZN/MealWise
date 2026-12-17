-- Lock down default table grants, then grant only the operations required by v1.
revoke all on table
  public.profiles,
  public.households,
  public.household_members,
  public.recipes,
  public.recipe_ingredients,
  public.meal_plans,
  public.meal_plan_items
from anon, authenticated, public;

grant select, update on public.profiles to authenticated;
grant select, update, delete on public.households to authenticated;
grant select, update, delete on public.household_members to authenticated;
grant select, insert, update, delete on public.recipes to authenticated;
grant select, insert, update, delete on public.recipe_ingredients to authenticated;
grant select, insert, update, delete on public.meal_plans to authenticated;
grant select, insert, update, delete on public.meal_plan_items to authenticated;
