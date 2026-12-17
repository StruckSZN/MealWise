import Link from "next/link";
import {notFound} from "next/navigation";
import {createSupabaseServerClient} from "@/lib/supabase/server";
import AcceptHouseholdInvitation from "@/components/accept-household-invitation";
import {switchAccountForInvitationAction} from "@/app/auth/actions";

export default async function InvitationPage({params}:{params:Promise<{token:string}>}){
 const{token}=await params;
 if(!/^[a-f0-9]{64}$/.test(token))notFound();
 const invitePath=`/invite/${token}`;
 const authQuery=`?next=${encodeURIComponent(invitePath)}`;
 const supabase=await createSupabaseServerClient();
 const{data:{user}}=supabase?await supabase.auth.getUser():{data:{user:null}};

 return <main className="auth-page">
  <section className="auth-card">
   <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
   <p className="eyebrow">HOUSEHOLD INVITATION</p>
   <h1>Plan meals together.</h1>
   <p className="auth-copy">{user? `You’re signed in as ${user.email??"a MealWise user"}. Accept the invitation if this is the email address it was sent to.`:"Sign in or create an account using the email address this invitation was sent to. After email confirmation, MealWise will return you here to accept it."}</p>
   {user?<div className="invite-signed-in">
    <AcceptHouseholdInvitation token={token}/>
    <div className="invite-switch">
     <p>Using a different email address?</p>
     <form action={switchAccountForInvitationAction}>
      <input type="hidden" name="token" value={token}/>
      <button className="secondary-button" type="submit">Sign out and switch account</button>
     </form>
    </div>
   </div>:<div className="invite-auth-links"><Link className="primary" href={`/login${authQuery}`}>Sign in</Link><Link className="secondary-button" href={`/signup${authQuery}`}>Create account</Link></div>}
   <p className="auth-footnote">Invitation links expire after seven days and can only be accepted by an account with the invited, confirmed email address.</p>
  </section>
 </main>;
}
