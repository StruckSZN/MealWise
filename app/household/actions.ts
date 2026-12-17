"use server";
import {z} from "zod";import {revalidatePath} from "next/cache";import {createSupabaseServerClient} from "@/lib/supabase/server";import type {ActionState} from "@/lib/types/actions";
const splitList=(value:string)=>value.split(",").map(item=>item.trim()).filter(Boolean);
export async function saveHouseholdPreferencesAction(_state:ActionState,formData:FormData):Promise<ActionState>{
 const parsed=z.object({dietaryPatterns:z.array(z.string().trim().min(1).max(80)).max(20),allergens:z.string().max(3000),dislikedIngredients:z.string().max(4000)}).safeParse({dietaryPatterns:formData.getAll("dietaryPatterns"),allergens:String(formData.get("allergens")??""),dislikedIngredients:String(formData.get("dislikedIngredients")??"")});
 if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check the preference settings."};
 const allergens=splitList(parsed.data.allergens);const dislikes=splitList(parsed.data.dislikedIngredients);
 if(allergens.length>40)return{error:"Enter no more than 40 allergy or ingredient exclusions."};
 if(dislikes.length>60)return{error:"Enter no more than 60 disliked ingredients."};
 if([...allergens,...dislikes].some(item=>item.length>80))return{error:"Each allergy or disliked ingredient must be 80 characters or fewer."};
 const supabase=await createSupabaseServerClient();if(!supabase)return{error:"Supabase is not configured yet."};
 const{data:{user},error:userError}=await supabase.auth.getUser();if(userError||!user)return{error:"Your session has expired. Sign in again."};
 const{data:membership,error:membershipError}=await supabase.from("household_members").select("household_id,role").eq("user_id",user.id).limit(1).maybeSingle();
 if(membershipError||!membership)return{error:"No household is linked to this account."};
 if(membership.role!=="owner"&&membership.role!=="admin")return{error:"Only household owners and admins can edit shared dietary preferences."};
 const{error}=await supabase.rpc("save_household_dietary_preferences",{p_household_id:membership.household_id,p_dietary_patterns:parsed.data.dietaryPatterns,p_allergens:allergens,p_disliked_ingredients:dislikes});
 if(error)return{error:error.message};
 revalidatePath("/household");revalidatePath("/");revalidatePath("/planner");return{message:"Household dietary preferences saved."};
}
