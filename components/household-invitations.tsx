"use client";

import {useActionState,useState} from "react";
import {createHouseholdInvitationAction,revokeHouseholdInvitationAction,type InvitationState} from "@/app/household/actions";

type Invitation={id:string;invite_email:string;expires_at:string;created_at:string};
const initial:InvitationState={};

export default function HouseholdInvitations({canManage,invitations}:{canManage:boolean;invitations:Invitation[]}){
 const[state,formAction,pending]=useActionState(createHouseholdInvitationAction,initial);
 const[copied,setCopied]=useState(false);
 if(!canManage)return null;
 async function copyLink(){
  if(!state.inviteUrl)return;
  try{await navigator.clipboard.writeText(state.inviteUrl);setCopied(true);}
  catch{setCopied(false);}
 }
 return <section className="preferences-card household-invitations">
  <div className="preferences-intro">
   <h2>Invite household members</h2>
   <p>Create a private invitation link for someone you trust. The link expires after seven days and can only be accepted by an account using the invited email address.</p>
  </div>
  <form action={formAction} className="invitation-form">
   <label htmlFor="invite-email">Email address</label>
   <div className="invitation-input-row">
    <input id="invite-email" name="email" type="email" autoComplete="email" placeholder="family@example.com" required maxLength={254}/>
    <button className="primary" type="submit" disabled={pending}>{pending?"Creating…":"Create invite link"}</button>
   </div>
   {state.error&&<p className="form-error" role="alert">{state.error}</p>}
   {state.message&&<p className="form-success" role="status">{state.message}</p>}
   {state.inviteUrl&&<div className="invite-link-box"><input aria-label="Invitation link" readOnly value={state.inviteUrl}/><button type="button" className="secondary-button" onClick={copyLink}>{copied?"Copied":"Copy link"}</button></div>}
  </form>
  <div className="invitation-list">
   <h3>Pending invitations</h3>
   {invitations.length===0?<p className="field-hint">No pending invitations.</p>:invitations.map(invite=><div className="invitation-row" key={invite.id}>
    <div><strong>{invite.invite_email}</strong><span>Expires {new Date(invite.expires_at).toLocaleDateString()}</span></div>
    <form action={revokeHouseholdInvitationAction}><input type="hidden" name="invitationId" value={invite.id}/><button className="text-danger" type="submit">Revoke</button></form>
   </div>)}
  </div>
 </section>;
}
