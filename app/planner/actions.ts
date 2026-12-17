"use server";
import {z} from "zod";import {revalidatePath} from "next/cache";import {createSupabaseServerClient} from "@/lib/supabase/server";import type {ActionState} from "@/lib/types/actions";
const dateValue=z.string().regex(/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/).refine(v=>!Number.isNaN(Date.parse(v))&&new Date(v+"T00:00:00Z").toISOString().slice(0,10)===v,"Enter a valid calendar date.");
export async function saveMealPlanSlotAction(_state:ActionState,formData:FormData):Promise<ActionState>{
 const parsed=z.object({weekStartDate:dateValue,plannedFor:dateValue,mealType:z.enum(["breakfast","lunch","dinner","snack"]),recipeId:z.string(),servings:z.coerce.number().positive().max(100),intent:z.enum(["save","remove"])}).safeParse({weekStartDate:formData.get("weekStartDate"),plannedFor:formData.get("plannedFor"),mealType:formData.get("mealType"),recipeId:formData.get("recipeId")??"",servings:formData.get("servings")??1,intent:formData.get("intent")??"save"});
 if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check the meal details."};
 const start=new Date(parsed.data.weekStartDate+"T00:00:00Z");const date=new Date(parsed.data.plannedFor+"T00:00:00Z");const offset=Math.round((date.getTime()-start.getTime())/86400000);if(offset<0||offset>6)return{error:"That date is outside the selected week."};
 if(parsed.data.intent==="save"&&!z.string().uuid().safeParse(parsed.data.recipeId).success)return{error:"Choose a recipe for this meal."};
 const supabase=await createSupabaseServerClient();if(!supabase)return{error:"Supabase is not configured yet."};
 const{data:{user},error:userError}=await supabase.auth.getUser();if(userError||!user)return{error:"Your session has expired. Sign in again."};
 const{data:membership,error:membershipError}=await supabase.from("household_members").select("household_id").eq("user_id",user.id).limit(1).maybeSingle();if(membershipError||!membership)return{error:"No household is linked to this account."};
 const{error}=await supabase.rpc("set_meal_plan_item",{p_household_id:membership.household_id,p_week_start_date:parsed.data.weekStartDate,p_planned_for:parsed.data.plannedFor,p_meal_type:parsed.data.mealType,p_recipe_id:parsed.data.intent==="remove"?null:parsed.data.recipeId,p_servings:parsed.data.servings});
 if(error)return{error:error.message};revalidatePath("/");revalidatePath("/planner");return{message:parsed.data.intent==="remove"?"Meal removed.":"Meal saved."};
}
