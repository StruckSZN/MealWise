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


type GeneratorRecipeRow = {
 id: string;
 title: string;
 servings: number;
 dietary_tags: string[] | null;
 recipe_ingredients: { ingredient_name: string }[] | null;
};

function normalizePlannerText(value: string) {
 return value.toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
}

function containsExcludedPhrase(ingredient: string, exclusion: string) {
 const normalizedIngredient = ` ${normalizePlannerText(ingredient)} `;
 const normalizedExclusion = normalizePlannerText(exclusion);
 if (normalizedExclusion.length === 0) return false;
 const singular = normalizedExclusion.replace(/s$/, "");
 const plural = normalizedExclusion.endsWith("s") ? normalizedExclusion : normalizedExclusion + "s";
 return [normalizedExclusion, singular, plural].some((phrase) => normalizedIngredient.includes(` ${phrase} `));
}

function stablePlannerHash(value: string) {
 let hash = 2166136261;
 for (let index = 0; index < value.length; index += 1) {
  hash = Math.imul(hash ^ value.charCodeAt(index), 16777619);
 }
 return hash >>> 0;
}

export async function fillOpenMealSlotsAction(
 _state: ActionState,
 formData: FormData
): Promise<ActionState> {
 const parsedWeek = dateValue.safeParse(formData.get("weekStartDate"));
 if (!parsedWeek.success) return { error: "Choose a valid week to generate." };
 const weekStartDate = parsedWeek.data;
 if (new Date(weekStartDate + "T00:00:00Z").getUTCDay() !== 1) {
  return { error: "The selected week must start on Monday." };
 }

 const supabase = await createSupabaseServerClient();
 if (!supabase) return { error: "Supabase is not configured yet." };
 const { data: { user }, error: userError } = await supabase.auth.getUser();
 if (userError || !user) return { error: "Your session has expired. Sign in again." };

 const { data: membership, error: membershipError } = await supabase
  .from("household_members").select("household_id")
  .eq("user_id", user.id).limit(1).maybeSingle();
 if (membershipError || !membership) return { error: "No household is linked to this account." };

 const [recipeResult, preferenceResult, planResult] = await Promise.all([
  supabase.from("recipes")
   .select("id,title,servings,dietary_tags,recipe_ingredients(ingredient_name)")
   .eq("household_id", membership.household_id)
   .order("title"),
  supabase.from("household_dietary_preferences")
   .select("dietary_patterns,allergens,disliked_ingredients")
   .eq("household_id", membership.household_id).maybeSingle(),
  supabase.from("meal_plans")
   .select("id").eq("household_id", membership.household_id)
   .eq("week_start_date", weekStartDate).maybeSingle()
 ]);

 if (recipeResult.error || preferenceResult.error || planResult.error) {
  return { error: "We couldn't load the household recipes and preferences. Please try again." };
 }

 const recipes = (recipeResult.data ?? []) as unknown as GeneratorRecipeRow[];
 if (recipes.length === 0) return { error: "Add a few recipes before filling the meal planner." };

 let existing: { planned_for: string; meal_type: string; recipe_id: string | null }[] = [];
 if (planResult.data) {
  const { data, error } = await supabase.from("meal_plan_items")
   .select("planned_for,meal_type,recipe_id").eq("meal_plan_id", planResult.data.id);
  if (error) return { error: "We couldn't load the existing meal slots. Please try again." };
  existing = data ?? [];
 }

 const patterns = (preferenceResult.data?.dietary_patterns ?? []).map((item: string) => normalizePlannerText(item));
 const exclusions = [
  ...(preferenceResult.data?.allergens ?? []),
  ...(preferenceResult.data?.disliked_ingredients ?? [])
 ].map((item: string) => item.trim()).filter(Boolean);

 // Match the database RPC's rules: every selected dietary tag is required,
 // and excluded ingredient phrases are checked against the recorded ingredients.
 const eligible = recipes.filter((recipe) => {
  const tags = (recipe.dietary_tags ?? []).map((tag) => normalizePlannerText(tag));
  if (patterns.some((pattern: string) => !tags.includes(pattern))) return false;
  const ingredients = recipe.recipe_ingredients ?? [];
  if (exclusions.length > 0 && ingredients.length === 0) return false;
  return !ingredients.some((ingredient) =>
   exclusions.some((exclusion: string) => containsExcludedPhrase(ingredient.ingredient_name, exclusion))
  );
 });

 if (eligible.length === 0) {
  return { error: "No recipes match all saved dietary tags and recorded ingredient exclusions. Add complete ingredients and tags, or review the household preferences." };
 }

 const occupied = new Set(existing.map((item) => `${item.planned_for}:${item.meal_type}`));
 const usedRecipes = new Set(existing.map((item) => item.recipe_id).filter((id): id is string => Boolean(id)));
 const mealTypes = ["breakfast", "lunch", "dinner"] as const;
 const entries: { planned_for: string; meal_type: string; recipe_id: string; servings: number }[] = [];

 for (let day = 0; day < 7; day += 1) {
  const date = new Date(weekStartDate + "T12:00:00Z");
  date.setUTCDate(date.getUTCDate() + day);
  const plannedFor = date.toISOString().slice(0, 10);

  for (const mealType of mealTypes) {
   if (occupied.has(`${plannedFor}:${mealType}`)) continue;
   const freshCandidates = eligible.filter((recipe) => !usedRecipes.has(recipe.id));
   const pool = freshCandidates.length > 0 ? freshCandidates : eligible;
   const chosen = [...pool].sort((left, right) =>
    stablePlannerHash(`${weekStartDate}:${plannedFor}:${mealType}:${left.id}`) -
    stablePlannerHash(`${weekStartDate}:${plannedFor}:${mealType}:${right.id}`)
   )[0];

   entries.push({ planned_for: plannedFor, meal_type: mealType, recipe_id: chosen.id, servings: 2 });
   usedRecipes.add(chosen.id);
  }
 }

 if (entries.length === 0) return { message: "This week is already fully planned. Existing meals were left unchanged." };

 const { data: inserted, error } = await supabase.rpc("fill_open_meal_slots", {
  p_household_id: membership.household_id,
  p_week_start_date: weekStartDate,
  p_entries: entries
 });
 if (error) {
  return { error: "The plan couldn't be saved. One or more recipes may no longer match the household's dietary settings." };
 }

 revalidatePath("/");
 revalidatePath("/planner");
 return { message: `Added ${inserted ?? 0} meals to open slots. Existing meals were preserved.` };
}
