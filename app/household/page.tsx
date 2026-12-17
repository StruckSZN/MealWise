import Link from "next/link";
import {redirect} from "next/navigation";
import HouseholdPreferencesForm from "@/components/household-preferences-form";
import HouseholdInvitations from "@/components/household-invitations";
import {createSupabaseServerClient} from "@/lib/supabase/server";

export default async function HouseholdPage(){
 const supabase=await createSupabaseServerClient();
 if(!supabase)redirect("/");
 const{data:{user}}=await supabase.auth.getUser();
 if(!user)redirect("/login");
 const{data:membership}=await supabase.from("household_members")
  .select("household_id,role").eq("user_id",user.id).limit(1).maybeSingle();
 if(!membership)redirect("/onboarding");

 const canManage=membership.role==="owner"||membership.role==="admin";
 const[{data:household},{data:preferences},{data:invitations}]=await Promise.all([
  supabase.from("households").select("name").eq("id",membership.household_id).single(),
  supabase.from("household_dietary_preferences").select("dietary_patterns,allergens,disliked_ingredients").eq("household_id",membership.household_id).maybeSingle(),
  canManage
   ?supabase.from("household_invitations").select("id,invite_email,expires_at,created_at").eq("household_id",membership.household_id).eq("status","pending").gt("expires_at",new Date().toISOString()).order("created_at",{ascending:false})
   :Promise.resolve({data:[]})
 ]);

 return <main className="main standalone-page">
  <div className="household-settings">
   <header className="library-toolbar">
    <div><p className="eyebrow">SHARED HOUSEHOLD SPACE</p><h1 className="h1">{household?.name??"Household settings"}</h1><p className="sub">Manage who can plan, shop and cook together.</p></div>
    <Link href="/planner" className="secondary-button">Open meal planner</Link>
   </header>
   <HouseholdInvitations canManage={canManage} invitations={invitations??[]}/>
   <section className="preferences-card">
    <div className="preferences-intro"><h2>Dietary preferences and exclusions</h2><p>These settings apply to the household as a whole. Listed allergens are intended as non-negotiable exclusions for future recipe checks and meal recommendations.</p></div>
    <HouseholdPreferencesForm canEdit={canManage} initial={{dietaryPatterns:preferences?.dietary_patterns??[],allergens:preferences?.allergens??[],dislikedIngredients:preferences?.disliked_ingredients??[]}}/>
   </section>
   <p className="preferences-disclaimer">MealWise records the exclusions you enter; it does not independently verify product labels, cross-contact risk, or the accuracy of third-party recipe data. Always check food packaging and preparation details.</p>
  </div>
 </main>;
}
