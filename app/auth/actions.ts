"use server";

import {z} from "zod";
import {redirect} from "next/navigation";
import {createSupabaseServerClient} from "@/lib/supabase/server";
import {getSafeReturnPath} from "@/lib/auth/redirect";
import type {ActionState} from "@/lib/types/actions";

const credentials=z.object({
  email:z.string().trim().email("Enter a valid email address."),
  password:z.string().min(8,"Password must be at least 8 characters.")
});

export async function signInAction(_state:ActionState,formData:FormData):Promise<ActionState>{
  const parsed=credentials.safeParse({email:formData.get("email"),password:formData.get("password")});
  if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check your sign-in details."};
  const supabase=await createSupabaseServerClient();
  if(!supabase)return{error:"Supabase is not configured. Add its URL and publishable key to .env.local."};
  const{error}=await supabase.auth.signInWithPassword(parsed.data);
  if(error)return{error:"We couldn't sign you in with those credentials."};

  const destination=getSafeReturnPath(formData.get("next"),"/");
  redirect(destination);
}

export async function signUpAction(_state:ActionState,formData:FormData):Promise<ActionState>{
  const parsed=z.object({
    displayName:z.string().trim().min(1).max(80),
    email:z.string().trim().email(),
    password:z.string().min(8)
  }).safeParse({
    displayName:formData.get("displayName"),
    email:formData.get("email"),
    password:formData.get("password")
  });
  if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check the information entered."};
  const supabase=await createSupabaseServerClient();
  if(!supabase)return{error:"Supabase is not configured. Add its URL and publishable key to .env.local."};

  const destination=getSafeReturnPath(formData.get("next"),"/onboarding");
  const site=process.env.NEXT_PUBLIC_SITE_URL??"http://localhost:3000";
  const callback=new URL("/auth/callback",site);
  callback.searchParams.set("next",destination);

  const{data,error}=await supabase.auth.signUp({
    email:parsed.data.email,
    password:parsed.data.password,
    options:{
      data:{display_name:parsed.data.displayName},
      emailRedirectTo:callback.toString()
    }
  });
  if(error)return{error:error.message};
  if(data.session)redirect(destination);
  return{message:"Account created. Check your email to confirm your address, then continue to your invitation or sign in."};
}

export async function requestPasswordResetAction(_state:ActionState,formData:FormData):Promise<ActionState>{
  const parsed=z.object({email:z.string().trim().email("Enter a valid email address.")}).safeParse({email:formData.get("email")});
  if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Enter a valid email address."};
  const supabase=await createSupabaseServerClient();
  if(!supabase)return{error:"Supabase is not configured. Add its URL and publishable key to .env.local."};
  const site=process.env.NEXT_PUBLIC_SITE_URL??"http://localhost:3000";
  const redirectTo=new URL("/auth/callback?next=%2Freset-password",site).toString();
  const{error}=await supabase.auth.resetPasswordForEmail(parsed.data.email,{redirectTo});
  if(error)return{error:"We couldn't send a reset email right now. Please try again later."};
  return{message:"If an account exists for that email, a password-reset link will arrive shortly."};
}

export async function updatePasswordAction(_state:ActionState,formData:FormData):Promise<ActionState>{
  const parsed=z.object({
    password:z.string().min(8,"Use at least 8 characters."),
    confirmPassword:z.string()
  }).refine(value=>value.password===value.confirmPassword,{message:"The passwords do not match.",path:["confirmPassword"]})
    .safeParse({password:formData.get("password"),confirmPassword:formData.get("confirmPassword")});
  if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check your new password."};
  const supabase=await createSupabaseServerClient();
  if(!supabase)return{error:"Supabase is not configured."};
  const{data:{user},error:userError}=await supabase.auth.getUser();
  if(userError||!user)return{error:"Your reset session is missing or expired. Request a new reset email."};
  const{error}=await supabase.auth.updateUser({password:parsed.data.password});
  if(error)return{error:error.message};
  redirect("/");
}

export async function signOutAction(){
  const supabase=await createSupabaseServerClient();
  if(supabase)await supabase.auth.signOut();
  redirect("/login");
}


/**
 * Sign out an account that cannot accept this invite, then return the browser
 * to the same invitation after the user signs into the invited email.
 */
export async function switchAccountForInvitationAction(formData:FormData):Promise<void>{
  const parsed=z.string().regex(/^[a-f0-9]{64}$/).safeParse(formData.get("token"));
  if(!parsed.success)redirect("/login");

  const supabase=await createSupabaseServerClient();
  if(supabase)await supabase.auth.signOut();

  const invitePath=`/invite/${parsed.data}`;
  redirect(`/login?next=${encodeURIComponent(invitePath)}`);
}
