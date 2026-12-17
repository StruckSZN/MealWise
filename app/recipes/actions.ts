"use server";
import {z} from "zod";import {redirect} from "next/navigation";import {revalidatePath} from "next/cache";import {createSupabaseServerClient} from "@/lib/supabase/server";import type {ActionState} from "@/lib/types/actions";
const optionalMinutes=z.preprocess(v=>v===""||v===null?undefined:v,z.coerce.number().int().min(0).max(1440).optional());
const optionalUrl=z.string().trim().max(1000).refine(v=>v===""||z.string().url().safeParse(v).success,"Enter a valid URL or leave this field empty.");
const ingredientSchema=z.object({name:z.string().trim().min(1).max(120),quantity:z.string().trim().regex(/^$|^[0-9]+([.][0-9]{1,3})?$/,"Use a non-negative quantity with up to 3 decimals."),unit:z.string().trim().max(40)});
export async function saveRecipeAction(_state:ActionState,formData:FormData):Promise<ActionState>{
 const parsed=z.object({recipeId:z.string(),title:z.string().trim().min(1,"Recipe title is required.").max(160),description:z.string().trim().max(2000),imageUrl:optionalUrl,sourceUrl:optionalUrl,prepTimeMinutes:optionalMinutes,cookTimeMinutes:optionalMinutes,servings:z.coerce.number().positive().max(100),instructions:z.string().trim().min(1,"Add preparation instructions.").max(12000),dietaryTags:z.string().max(500),ingredientsJson:z.string()}).safeParse({
 recipeId:formData.get("recipeId")??"",title:formData.get("title"),description:formData.get("description")??"",imageUrl:formData.get("imageUrl")??"",sourceUrl:formData.get("sourceUrl")??"",prepTimeMinutes:formData.get("prepTimeMinutes")??"",cookTimeMinutes:formData.get("cookTimeMinutes")??"",servings:formData.get("servings"),instructions:formData.get("instructions"),dietaryTags:formData.get("dietaryTags")??"",ingredientsJson:formData.get("ingredientsJson")
 });
 if(!parsed.success)return{error:parsed.error.issues[0]?.message??"Check the recipe details."};
 if(parsed.data.recipeId&&!z.string().uuid().safeParse(parsed.data.recipeId).success)return{error:"Invalid recipe reference."};
 let rawIngredients:unknown;try{rawIngredients=JSON.parse(parsed.data.ingredientsJson);}catch{return{error:"Ingredient details could not be read. Please review the ingredient rows."};}
 const ingredientsParsed=z.array(ingredientSchema).min(1,"Add at least one ingredient.").max(100,"A recipe can have at most 100 ingredients.").safeParse(rawIngredients);
 if(!ingredientsParsed.success)return{error:ingredientsParsed.error.issues[0]?.message??"Check the ingredient rows."};
 const supabase=await createSupabaseServerClient();if(!supabase)return{error:"Supabase is not configured. Complete docs/SUPABASE_SETUP.md first."};
 const{data:{user},error:userError}=await supabase.auth.getUser();if(userError||!user)return{error:"Your session has expired. Sign in again."};
 const{data:membership,error:membershipError}=await supabase.from("household_members").select("household_id").eq("user_id",user.id).limit(1).maybeSingle();
 if(membershipError||!membership)return{error:"No household was found for this account. Complete household setup first."};
 const tags=[...new Set(parsed.data.dietaryTags.split(",").map(t=>t.trim().toLowerCase()).filter(Boolean))];
 const{error}=await supabase.rpc("save_recipe",{p_recipe_id:parsed.data.recipeId||null,p_household_id:membership.household_id,p_title:parsed.data.title,p_description:parsed.data.description||null,p_image_url:parsed.data.imageUrl||null,p_source_url:parsed.data.sourceUrl||null,p_prep_time_minutes:parsed.data.prepTimeMinutes??null,p_cook_time_minutes:parsed.data.cookTimeMinutes??null,p_servings:parsed.data.servings,p_instructions:parsed.data.instructions,p_dietary_tags:tags,p_ingredients:ingredientsParsed.data.map((item,index)=>({name:item.name,quantity:item.quantity===""?null:Number(item.quantity),unit:item.unit||null,sort_order:index}))});
 if(error)return{error:error.message};
 revalidatePath("/");revalidatePath("/recipes");redirect("/recipes");
}
export async function deleteRecipeAction(recipeId:string,_formData:FormData):Promise<void>{
 void _formData;
 if(!z.string().uuid().safeParse(recipeId).success)throw new Error("Invalid recipe reference.");
 const supabase=await createSupabaseServerClient();if(!supabase)redirect("/login");
 const{data:{user}}=await supabase.auth.getUser();if(!user)redirect("/login");
 const{data:membership}=await supabase.from("household_members").select("household_id").eq("user_id",user.id).limit(1).maybeSingle();
 if(!membership)redirect("/onboarding");
 const{error}=await supabase.from("recipes").delete().eq("id",recipeId).eq("household_id",membership.household_id);
 if(error)throw new Error("Could not delete this recipe.");
 revalidatePath("/");revalidatePath("/recipes");redirect("/recipes");
}
