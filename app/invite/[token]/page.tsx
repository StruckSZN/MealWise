import Link from "next/link";
import {notFound} from "next/navigation";
import {createSupabaseServerClient} from "@/lib/supabase/server";
import AcceptHouseholdInvitation from "@/components/accept-household-invitation";

export default async function InvitationPage({params}:{params:Promise<{token:string}>}){
 const{token}=await params;
 if(!/^[a-f0-9]{64}$/.test(token))notFound();
 const supabase=await createSupabaseServerClient();
 const{data:{user}}=supabase?await supabase.auth.getUser():{data:{user:null}};
 return <main className="auth-page">
  <section className="auth-card">
   <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
   <p className="eyebrow">HOUSEHOLD INVITATION</p>
   <h1>Plan meals together.</h1>
   <p className="auth-copy">{user? `You’re signed in as ${user.email??"a MealWise user"}. Accept the invitation to join this household.`:"Sign in with the email address this invitation was sent to. If you don’t have an account yet, create one first, then reopen this invitation link."}</p>
   {user?<AcceptHouseholdInvitation token={token}/>:<div className="invite-auth-links"><Link className="primary" href="/login">Sign in</Link><Link className="secondary-button" href="/signup">Create account</Link></div>}
   <p className="auth-footnote">Invitation links expire after seven days. Household invitations are restricted to the email address they were issued to.</p>
  </section>
 </main>;
}
