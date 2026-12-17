import {redirect} from "next/navigation";
import Dashboard, {type DashboardMealPreview, type DashboardPantryPreview, type DashboardRecipePreview} from "@/components/dashboard";
import SetupNotice from "@/components/setup-notice";
import {createSupabaseServerClient} from "@/lib/supabase/server";

function addDaysUtc(value:string,days:number){const date=new Date(value+"T12:00:00Z");date.setUTCDate(date.getUTCDate()+days);return date.toISOString().slice(0,10);}
function currentMondayUtc(){const date=new Date();date.setUTCHours(0,0,0,0);date.setUTCDate(date.getUTCDate()-((date.getUTCDay()+6)%7));return date.toISOString().slice(0,10);}

export default async function HomePage(){
 const supabase=await createSupabaseServerClient();
 if(!supabase)return <SetupNotice/>;
 const{data:{user}}=await supabase.auth.getUser();
 if(!user)redirect("/login");
 const{data:membership}=await supabase.from("household_members").select("household_id").eq("user_id",user.id).limit(1).maybeSingle();
 if(!membership)redirect("/onboarding");

 const householdId=membership.household_id;
 const[{data:household},recipesResult,pantryResult,planResult,shoppingListResult,expiringResult,recentRecipesResult]=await Promise.all([
  supabase.from("households").select("name").eq("id",householdId).single(),
  supabase.from("recipes").select("id",{count:"exact",head:true}).eq("household_id",householdId),
  supabase.from("pantry_items").select("id",{count:"exact",head:true}).eq("household_id",householdId),
  supabase.from("meal_plans").select("id").eq("household_id",householdId).eq("week_start_date",currentMondayUtc()).maybeSingle(),
  supabase.from("shopping_lists").select("id").eq("household_id",householdId).eq("week_start_date",currentMondayUtc()).maybeSingle(),
  supabase.from("pantry_items").select("id,ingredient_name,expires_on").eq("household_id",householdId).not("expires_on","is",null).lte("expires_on",addDaysUtc(currentMondayUtc(),13)).order("expires_on",{ascending:true}).limit(5),
  supabase.from("recipes").select("id,title,image_url,prep_time_minutes,cook_time_minutes,created_at").eq("household_id",householdId).order("created_at",{ascending:false}).limit(3)
 ]);

 let weeklyMeals:DashboardMealPreview[]=[];
 let mealsPlanned=0;
 if(planResult.data){
  const{data:planRows,count}=await supabase.from("meal_plan_items").select("planned_for,meal_type,recipe_id,servings",{count:"exact"}).eq("meal_plan_id",planResult.data.id).order("planned_for",{ascending:true});
  mealsPlanned=count??planRows?.length??0;
  const recipeIds=[...new Set((planRows??[]).map(row=>row.recipe_id).filter((id):id is string=>Boolean(id)))];
  const recipeMap=new Map<string,{title:string;image_url:string|null}>();
  if(recipeIds.length){
   const{data:plannedRecipes}=await supabase.from("recipes").select("id,title,image_url").eq("household_id",householdId).in("id",recipeIds);
   for(const recipe of plannedRecipes??[])recipeMap.set(recipe.id,{title:recipe.title,image_url:recipe.image_url});
  }
  weeklyMeals=(planRows??[]).map(row=>({
   plannedFor:row.planned_for,
   mealType:row.meal_type,
   recipeTitle:row.recipe_id?recipeMap.get(row.recipe_id)?.title??null:null,
   recipeImage:row.recipe_id?recipeMap.get(row.recipe_id)?.image_url??null:null
  }));
 }

 let shoppingItems=0;
 if(shoppingListResult.data){
  const result=await supabase.from("shopping_list_items").select("id",{count:"exact",head:true}).eq("shopping_list_id",shoppingListResult.data.id).eq("is_checked",false);
  shoppingItems=result.count??0;
 }

 const expiringSoon:DashboardPantryPreview[]=(expiringResult.data??[]).map(item=>({id:item.id,ingredientName:item.ingredient_name,expiresOn:item.expires_on!}));
 const recentRecipes:DashboardRecipePreview[]=(recentRecipesResult.data??[]).map(recipe=>({
  id:recipe.id,title:recipe.title,imageUrl:recipe.image_url,prepTimeMinutes:recipe.prep_time_minutes,cookTimeMinutes:recipe.cook_time_minutes
 }));

 return <Dashboard
  householdName={household?.name??"Your household"}
  email={user.email??""}
  weekStartDate={currentMondayUtc()}
  stats={{mealsPlanned,weeklyMealSlots:21,savedRecipes:recipesResult.count??0,pantryItems:pantryResult.count??0,shoppingItems}}
  weeklyMeals={weeklyMeals}
  expiringSoon={expiringSoon}
  recentRecipes={recentRecipes}
 />;
}
