"use client";

import { useActionState } from "react";
import { Sparkles } from "lucide-react";
import { fillOpenMealSlotsAction } from "@/app/planner/actions";
import type { ActionState } from "@/lib/types/actions";

const initialState: ActionState = {};

export default function GenerateWeekForm({
 weekStartDate, disabled
}: {
 weekStartDate: string; disabled: boolean;
}) {
 const [state, formAction, pending] = useActionState(fillOpenMealSlotsAction, initialState);

 return (
  <div className="generate-week-wrap">
   <form action={formAction} className="generate-week-form">
    <input type="hidden" name="weekStartDate" value={weekStartDate}/>
    <button className="primary" type="submit" disabled={pending || disabled}>
     <Sparkles size={14} style={{ display: "inline", marginRight: 6 }}/>
     {pending ? "Planning…" : "Fill open slots"}
    </button>
   </form>
   {state.error && <p className="form-error" role="alert">{state.error}</p>}
   {state.message && <p className="form-success" role="status">{state.message}</p>}
   {disabled && <p className="planner-generator-help">Add recipes to enable automatic planning.</p>}
  </div>
 );
}
