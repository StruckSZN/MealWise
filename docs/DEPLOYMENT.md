# MealWise deployment checklist (Vercel + Supabase)

This guide deploys the Next.js application to Vercel and connects it to a dedicated Supabase project. Do not use a production database for experiments or test data.

## 1. Create the Supabase project

1. Create a Supabase project in the intended region and save the database password in your password manager.
2. In **Project Settings → API**, copy the Project URL and the publishable key. The legacy anon key is accepted as a fallback.
3. Open **SQL Editor** and apply every migration in `supabase/migrations/` in filename order. The final migration is `20261217000110_enforce_single_household.sql`.
4. In **Authentication → Providers → Email**, enable email/password and keep email confirmation enabled.
5. Configure a verified SMTP provider before inviting real users. Supabase's default email service is not intended for production delivery.
6. Leave the Site URL set temporarily to your eventual production origin once known; add the callback redirect after Vercel assigns the URL.

## 2. Deploy to Vercel

1. Sign in to Vercel and choose **Add New → Project**.
2. Import the GitHub repository `StruckSZN/MealWise`.
3. Keep the detected framework as **Next.js**. Root directory: repository root. Build command: `npm run build`. Install command: `npm install`.
4. Add these Environment Variables for **Production**, **Preview**, and **Development** as appropriate:

   - `NEXT_PUBLIC_SUPABASE_URL` = Supabase Project URL
   - `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` = Supabase publishable key (or use `NEXT_PUBLIC_SUPABASE_ANON_KEY` as the legacy fallback)
   - `NEXT_PUBLIC_SITE_URL` = exact public origin for that environment (for example `https://your-project.vercel.app`, no trailing slash)

5. Deploy. Wait for the Vercel build to complete, then copy the assigned `.vercel.app` URL.

## 3. Configure Supabase redirects for the deployed URL

In **Supabase → Authentication → URL Configuration**:

- Set **Site URL** to the exact production origin from Vercel.
- Add the exact callback URL `https://YOUR-DEPLOYMENT-DOMAIN/auth/callback` to allowed redirect URLs.
- If you use Vercel Preview deployments, add a carefully scoped preview callback pattern supported by Supabase's redirect allow-list. Do not use an unrestricted wildcard.
- Add any custom domain callback after attaching the custom domain in Vercel.

Update the Vercel Production value of `NEXT_PUBLIC_SITE_URL` to the same exact production origin, then redeploy so the runtime receives it.

## 4. Smoke-test before sharing

Use a fresh test email address and verify:

- Landing page loads over HTTPS on desktop and mobile.
- Sign-up sends a confirmation email and the callback returns to the app.
- Sign-in, sign-out, password reset and reset completion work.
- Household creation works; a second household creation for the same account is rejected.
- Recipe create/edit/delete and structured ingredients work.
- Dietary preferences and ingredient exclusions save correctly.
- Planner assignment and Fill open slots preserve existing meals.
- Pantry CRUD works.
- Shopping list generation, manual items, check-offs and regeneration preserve manual/checked items.
- A second household account cannot read or modify the first household's data.
- PWA install prompt/manifest and offline fallback behave as expected.

## 5. Before public launch

- Use verified SMTP and test deliverability, rate limits and abuse protections.
- Review Supabase RLS policies and Auth settings against the live project; CI's PostgreSQL harness is not a live Supabase security audit.
- Configure database backups and recovery expectations.
- Add privacy policy, terms, contact/support channel and data deletion process.
- Review recipe content licensing and user-submitted content handling.
- Confirm the allergen disclaimer is visible: ingredient text matching cannot detect synonyms, hidden ingredients, substitutions, label warnings or cross-contact. Users must inspect packaging and recipe details.
- Confirm monitoring and error reporting are in place.

## Important product limitations

The first release is free and rules-based. Meal generation is not AI-generated and is not a medical/allergen safety guarantee. The UI currently supports one household membership per account; joining another household is blocked until household switching is implemented. Invitation links are shared manually; automatic invitation email is not connected.
