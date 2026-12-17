import Link from "next/link";
import {ForgotPasswordForm} from "@/components/password-reset-forms";

export default function ForgotPasswordPage(){
  return <main className="auth-page">
    <div className="auth-card">
      <Link href="/" className="auth-brand">Meal<span>Wise</span></Link>
      <p className="eyebrow">ACCOUNT RECOVERY</p>
      <h1 className="auth-title">Reset your password.</h1>
      <p className="auth-description">Enter the email address for your MealWise account. We’ll send a secure link if an account is registered.</p>
      <ForgotPasswordForm/>
    </div>
  </main>;
}
