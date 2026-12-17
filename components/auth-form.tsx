"use client";

import Link from "next/link";
import {useActionState} from "react";
import {signInAction,signUpAction} from "@/app/auth/actions";
import type {ActionState} from "@/lib/types/actions";

const initial:ActionState={};

export default function AuthForm({
 mode,returnTo=""
}:{mode:"login"|"signup";returnTo?:string}){
 const signup=mode==="signup";
 const[actionState,formAction,pending]=useActionState(signup?signUpAction:signInAction,initial);
 const nextQuery=returnTo? `?next=${encodeURIComponent(returnTo)}`:"";

 return <form action={formAction} className="auth-form">
  {returnTo&&<input type="hidden" name="next" value={returnTo}/>}
  {signup&&<label>Your name<input name="displayName" autoComplete="name" required maxLength={80} placeholder="Alex Morgan"/></label>}
  <label>Email address<input name="email" type="email" autoComplete="email" required placeholder="you@example.com"/></label>
  <label>Password<input name="password" type="password" autoComplete={signup?"new-password":"current-password"} required minLength={8} placeholder="At least 8 characters"/></label>
  {actionState.error&&<p className="form-error" role="alert">{actionState.error}</p>}
  {actionState.message&&<p className="form-success" role="status">{actionState.message}</p>}
  <button className="primary auth-submit" type="submit" disabled={pending}>{pending?"Please wait…":signup?"Create free account":"Sign in"}</button>
  <>
   {!signup&&<p className="auth-switch"><Link href="/forgot-password">Forgot your password?</Link></p>}
   <p className="auth-switch">{signup?"Already have an account? ":"New to MealWise? "}<Link href={signup?`/login${nextQuery}`:`/signup${nextQuery}`}>{signup?"Sign in":"Create an account"}</Link></p>
  </>
 </form>;
}
