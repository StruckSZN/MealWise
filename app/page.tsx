import {redirect} from "next/navigation";
import Dashboard from "@/components/dashboard";
import SetupNotice from "@/components/setup-notice";
import {createSupabaseServerClient} from "@/lib/supabase/server";

function currentMondayUtc(){const date=new Date();date.setUTCHours(0,0,0,0);date.setUTCDate(date.getUTCDate()-((date.getUTCDay()+6)%7));return date.toISOString().slice(0,10);}

export default async function HomePage(){
 const supabase=await createSupabaseServerClient();
 if(!supabase)return <SetupNotice/>;
 const{data:{user}}=await supabase.auth.getUser();
 if(!user)redirect("/login");
 const{data:membership}=await supabase.from("household_members").select("household_id").eq("user_id",user.id).limit(1).maybeSingle();
 if(!membership)redirect("/onboarding");
 const householdId=membership.household_id;
 const{data:household}=await supabase.from("households").select("name").eq("id",householdId).single();
 const weekStartDate=currentMondayUtc();
 const[recipesResult,pantryResult,planResult,shoppingListResult]=await Promise.all([
  supabase.from("recipes").select("id",{count:"exact",head:true}).eq("household_id",householdId),
  supabase.from("pantry_items").select("id",{count:"exact",head:true}).eq("household_id",householdId),
  supabase.from("meal_plans").select("id").eq("household_id",householdId).eq("week_start_date",weekStartDate).maybeSingle(),
  supabase.from("shopping_lists").select("id").eq("household_id",householdId).eq("week_start_date",weekStartDate).maybeSingle()
 ]);
 let mealsPlanned=0;
 if(planResult.data){const result=await supabase.from("meal_plan_items").select("id",{count:"exact",head:true}).eq("meal_plan_id",planResult.data.id);mealsPlanned=result.count??0;}
 let shoppingItems=0;
 if(shoppingListResult.data){const result=await supabase.from("shopping_list_items").select("id",{count:"exact",head:true}).eq("shopping_list_id",shoppingListResult.data.id).eq("is_checked",false);shoppingItems=result.count??0;}
 return <Dashboard householdName={household?.name??"Your household"} email={user.email??""} stats={{mealsPlanned,weeklyMealSlots:21,savedRecipes:recipesResult.count??0,pantryItems:pantryResult.count??0,shoppingItems}}/>;
}
