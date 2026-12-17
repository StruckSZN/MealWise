"use client";
import Link from "next/link";
import {useActionState} from "react";
import {requestPasswordResetAction,updatePasswordAction} from "@/app/auth/actions";
import type {ActionState} from "@/lib/types/actions";

const initial:ActionState={};

export function ForgotPasswordForm(){
  const[state,formAction,pending]=useActionState(requestPasswordResetAction,initial);
  return <form action={formAction} className="auth-form">
    <label>Email address<input name="email" type="email" autoComplete="email" required placeholder="you@example.com"/></label>
    {state.error&&<p className="form-error" role="alert">{state.error}</p>}
    {state.message&&<p className="form-success" role="status">{state.message}</p>}
    <button className="primary auth-submit" type="submit" disabled={pending}>{pending?"Sending…":"Send reset link"}</button>
    <p className="auth-switch"><Link href="/login">Back to sign in</Link></p>
  </form>;
}

export function NewPasswordForm(){
  const[state,formAction,pending]=useActionState(updatePasswordAction,initial);
  return <form action={formAction} className="auth-form">
    <label>New password<input name="password" type="password" autoComplete="new-password" required minLength={8} placeholder="At least 8 characters"/></label>
    <label>Confirm new password<input name="confirmPassword" type="password" autoComplete="new-password" required minLength={8} placeholder="Enter the password again"/></label>
    {state.error&&<p className="form-error" role="alert">{state.error}</p>}
    <button className="primary auth-submit" type="submit" disabled={pending}>{pending?"Updating…":"Update password"}</button>
  </form>;
}
