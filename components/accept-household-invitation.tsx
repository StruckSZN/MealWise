"use client";

import {useActionState} from "react";
import {acceptHouseholdInvitationAction} from "@/app/household/actions";
import type {ActionState} from "@/lib/types/actions";

const initial:ActionState={};
export default function AcceptHouseholdInvitation({token}:{token:string}){
 const[state,formAction,pending]=useActionState(acceptHouseholdInvitationAction,initial);
 return <form action={formAction} className="auth-form">
  <input type="hidden" name="token" value={token}/>
  {state.error&&<p className="form-error" role="alert">{state.error}</p>}
  <button className="primary auth-submit" type="submit" disabled={pending}>{pending?"Joining household…":"Accept invitation"}</button>
 </form>;
}
