"use client";

import Link from "next/link";
import { useMemo } from "react";
import { ChevronLeft, ChevronRight, CalendarDays } from "lucide-react";
import PlannerSlot from "@/components/planner-slot";
import GenerateWeekForm from "@/components/generate-week-form";

type RecipeOption = { id: string; title: string };
type MealItem = {
 id: string;
 planned_for: string;
 meal_type: "breakfast" | "lunch" | "dinner";
 recipe_id: string | null;
 servings: number;
};

function addDays(date: string, days: number) {
 const value = new Date(date + "T12:00:00Z");
 value.setUTCDate(value.getUTCDate() + days);
 return value.toISOString().slice(0, 10);
}

function labelDate(date: string) {
 return new Intl.DateTimeFormat("en-US", {
  weekday: "short", month: "short", day: "numeric", timeZone: "UTC"
 }).format(new Date(date + "T12:00:00Z"));
}

export default function MealPlanner({
 weekStartDate, recipes, items
}: {
 weekStartDate: string; recipes: RecipeOption[]; items: MealItem[];
}) {
 const days = useMemo(() => Array.from({ length: 7 }, (_, index) => addDays(weekStartDate, index)), [weekStartDate]);
 const meals = ["breakfast", "lunch", "dinner"] as const;
 const previous = addDays(weekStartDate, -7);
 const next = addDays(weekStartDate, 7);

 return (
  <div className="planner-page">
   <header className="planner-header">
    <div>
     <p className="eyebrow">YOUR HOUSEHOLD SCHEDULE</p>
     <h1 className="h1">Meal planner</h1>
     <p className="sub">Build the week together, one meal at a time.</p>
    </div>
    <div className="planner-header-actions">
     <GenerateWeekForm weekStartDate={weekStartDate} disabled={recipes.length === 0}/>
     <Link href="/recipes" className="secondary-button">Manage recipes</Link>
    </div>
   </header>

   <section className="planner-board">
    <div className="planner-board-head">
     <div className="planner-week-label"><CalendarDays size={17}/><strong>{labelDate(weekStartDate)} – {labelDate(addDays(weekStartDate, 6))}</strong></div>
     <div className="planner-week-nav">
      <Link href={`/planner?week=${previous}`} className="icon-btn" aria-label="Previous week"><ChevronLeft size={16}/></Link>
      <Link href="/planner" className="secondary-button">This week</Link>
      <Link href={`/planner?week=${next}`} className="icon-btn" aria-label="Next week"><ChevronRight size={16}/></Link>
     </div>
    </div>
    {recipes.length === 0 && <div className="planner-empty"><p>You need at least one recipe before you can fill the planner.</p><Link className="primary action-link" href="/recipes/new">Add your first recipe</Link></div>}
    <div className="planner-grid-wrap">
     <div className="planner-grid">
      <div className="planner-grid-corner">MEAL</div>
      {days.map(day => <div className="planner-day-head" key={day}>{labelDate(day)}</div>)}
      {meals.map(meal => (
       <div className="planner-grid-row" key={meal}>
        <div className="planner-meal-label">{meal}</div>
        {days.map(day => {
         const item = items.find(entry => entry.planned_for === day && entry.meal_type === meal) ?? null;
         return <div className="planner-cell" key={day}><PlannerSlot weekStartDate={weekStartDate} plannedFor={day} mealType={meal} recipes={recipes} item={item}/></div>;
        })}
       </div>
      ))}
     </div>
    </div>
    <p className="planner-footnote">
     Filling open slots uses exact saved dietary tags and text-matches against recorded ingredient names. It does not verify packaging, hidden ingredients, substitutions or cross-contact; review every recipe before serving.
    </p>
   </section>
  </div>
 );
}
