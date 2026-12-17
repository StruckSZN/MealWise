import Link from "next/link";
import AuthForm from "@/components/auth-form";
import {getSafeReturnPath} from "@/lib/auth/redirect";

export default async function SignupPage({
 searchParams
}:{
 searchParams:Promise<{next?:string}>
}){
 const params=await searchParams;
 const returnTo=getSafeReturnPath(params.next,"");
 return <main className="auth-page">
  <div className="auth-card">
   <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
   <p className="eyebrow">START PLANNING WELL</p>
   <h1 className="auth-title">Create your free account.</h1>
   <p className="auth-description">Set up a household, organize recipes, and make a plan that works for everyone.</p>
   <AuthForm mode="signup" returnTo={returnTo}/>
  </div>
  <p className="auth-footnote">No subscription or payment information required.</p>
 </main>;
}
