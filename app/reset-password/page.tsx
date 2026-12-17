import Link from "next/link";
import {redirect} from "next/navigation";
import {NewPasswordForm} from "@/components/password-reset-forms";
import {createSupabaseServerClient} from "@/lib/supabase/server";

export default async function ResetPasswordPage(){
  const supabase=await createSupabaseServerClient();
  if(!supabase)redirect("/login");
  const{data:{user}}=await supabase.auth.getUser();
  if(!user)redirect("/forgot-password?error=expired");
  return <main className="auth-page">
    <div className="auth-card">
      <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
      <p className="eyebrow">SECURE YOUR ACCOUNT</p>
      <h1 className="auth-title">Choose a new password.</h1>
      <p className="auth-description">Use at least eight characters. Your other account sessions may remain active depending on your Supabase Auth session settings.</p>
      <NewPasswordForm/>
    </div>
  </main>;
}
