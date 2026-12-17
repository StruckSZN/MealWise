import Link from "next/link";
import AuthForm from "@/components/auth-form";
import {getSafeReturnPath} from "@/lib/auth/redirect";

export default async function LoginPage({
 searchParams
}:{
 searchParams:Promise<{next?:string}>
}){
 const params=await searchParams;
 const returnTo=getSafeReturnPath(params.next,"");
 return <main className="auth-page">
  <div className="auth-card">
   <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
   <p className="eyebrow">WELCOME BACK</p>
   <h1 className="auth-title">Sign in to your kitchen.</h1>
   <p className="auth-description">Your recipes, plans, and household workspace are waiting.</p>
   <AuthForm mode="login" returnTo={returnTo}/>
  </div>
  <p className="auth-footnote">MealWise is free. Your household data stays private to its members.</p>
 </main>;
}
