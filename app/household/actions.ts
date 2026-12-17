"use server";

import {z} from "zod";
import {redirect} from "next/navigation";
import {revalidatePath} from "next/cache";
import {createSupabaseServerClient} from "@/lib/supabase/server";
import type {ActionState} from "@/lib/types/actions";

const splitList=(value:string)=>value.split(",").map(item=>item.trim()).filter(Boolean);

export async function saveHouseholdPreferencesAction(_state:ActionState,formData:FormData):Promise<ActionState>{
 const parsed=z.object({
  dietaryPatterns:z.array(z.string().trim().min(1).max(80)).max(20),
  allergens:z.string().max(3000),
  dislikedIngredients:z.string().max(4000)
 }).safeParse({
  dietaryPatterns:formData.getAll("dietaryPatterns"),
  allergens:String(formData.get("allergens")??""),
  dislikedIngredients:String(formData.get("dislikedIngredients")??"")
 });
 if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check the preference settings."};
 const allergens=splitList(parsed.data.allergens);
 const dislikes=splitList(parsed.data.dislikedIngredients);
 if(allergens.length>40)return{error:"Enter no more than 40 allergy or ingredient exclusions."};
 if(dislikes.length>60)return{error:"Enter no more than 60 disliked ingredients."};
 if([...allergens,...dislikes].some(item=>item.length>80))return{error:"Each allergy or disliked ingredient must be 80 characters or fewer."};

 const supabase=await createSupabaseServerClient();
 if(!supabase)return{error:"Supabase is not configured yet."};
 const{data:{user},error:userError}=await supabase.auth.getUser();
 if(userError||!user)return{error:"Your session has expired. Sign in again."};
 const{data:membership,error:membershipError}=await supabase.from("household_members")
  .select("household_id,role").eq("user_id",user.id).limit(1).maybeSingle();
 if(membershipError||!membership)return{error:"No household is linked to this account."};
 if(membership.role!=="owner"&&membership.role!=="admin")
  return{error:"Only household owners and admins can edit shared dietary preferences."};
 const{error}=await supabase.rpc("save_household_dietary_preferences",{
  p_household_id:membership.household_id,
  p_dietary_patterns:parsed.data.dietaryPatterns,
  p_allergens:allergens,
  p_disliked_ingredients:dislikes
 });
 if(error)return{error:error.message};
 revalidatePath("/household");revalidatePath("/");revalidatePath("/planner");
 return{message:"Household dietary preferences saved."};
}

export type InvitationState=ActionState & {inviteUrl?:string};

export async function createHouseholdInvitationAction(
 _state:InvitationState,
 formData:FormData
):Promise<InvitationState>{
 const parsed=z.string().trim().email("Enter a valid email address.").max(254)
  .safeParse(formData.get("email"));
 if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Enter a valid email address."};

 const supabase=await createSupabaseServerClient();
 if(!supabase)return{error:"Supabase is not configured yet."};
 const{data:{user},error:userError}=await supabase.auth.getUser();
 if(userError||!user)return{error:"Your session has expired. Sign in again."};
 const{data:membership,error:membershipError}=await supabase
  .from("household_members").select("household_id,role")
  .eq("user_id",user.id).limit(1).maybeSingle();
 if(membershipError||!membership)return{error:"No household is linked to this account."};
 if(membership.role!=="owner"&&membership.role!=="admin")
  return{error:"Only household owners and admins can invite members."};

 const{data:token,error}=await supabase.rpc("create_household_invitation",{
  p_household_id:membership.household_id,
  p_invitee_email:parsed.data.toLowerCase()
 });
 if(error||typeof token!=="string")
  return{error:error?.message??"We couldn't create the invitation. Please try again."};

 const origin=process.env.NEXT_PUBLIC_SITE_URL??"http://localhost:3000";
 const inviteUrl=new URL(`/invite/${token}`,origin).toString();
 revalidatePath("/household");
 return{message:"Invitation link created. Share it with the invited person.",inviteUrl};
}

export async function revokeHouseholdInvitationAction(formData:FormData):Promise<void>{
 const invitationId=z.string().uuid().safeParse(formData.get("invitationId"));
 if(!invitationId.success)throw new Error("Invalid invitation reference.");
 const supabase=await createSupabaseServerClient();
 if(!supabase)redirect("/login");
 const{data:{user}}=await supabase.auth.getUser();
 if(!user)redirect("/login");
 const{data:membership}=await supabase.from("household_members")
  .select("household_id,role").eq("user_id",user.id).limit(1).maybeSingle();
 if(!membership)redirect("/onboarding");
 if(membership.role!=="owner"&&membership.role!=="admin")
  throw new Error("Only household owners and admins can revoke invitations.");
 const{error}=await supabase.rpc("revoke_household_invitation",{
  p_household_id:membership.household_id,p_invitation_id:invitationId.data
 });
 if(error)throw new Error("Could not revoke that invitation.");
 revalidatePath("/household");
}

export async function acceptHouseholdInvitationAction(
 _state:ActionState,
 formData:FormData
):Promise<ActionState>{
 const parsed=z.string().regex(/^[a-f0-9]{64}$/).safeParse(formData.get("token"));
 if(!parsed.success)return{error:"This invitation link is invalid."};
 const supabase=await createSupabaseServerClient();
 if(!supabase)return{error:"Supabase is not configured yet."};
 const{data:{user},error:userError}=await supabase.auth.getUser();
 if(userError||!user)return{error:"Sign in before accepting this invitation."};
 const{error}=await supabase.rpc("accept_household_invitation",{p_token:parsed.data});
 if(error)return{error:error.message};
 revalidatePath("/");
 redirect("/");
}
