# Supabase setup

1. Create a Supabase project.
2. Run `supabase/migrations/20261217000100_initial_schema.sql` in the Supabase SQL Editor (or apply it with the Supabase CLI).
3. Under Project Settings → API, copy the Project URL and anon/public key.
4. Copy `.env.example` to `.env.local` and set `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, and `NEXT_PUBLIC_SITE_URL=http://localhost:3000`.
5. Under Authentication → URL Configuration, set the Site URL to `http://localhost:3000` and add `http://localhost:3000/auth/callback` to allowed redirects. Add your production domain before deployment.
6. Enable email/password under Authentication → Providers → Email. Configure verified SMTP for production.
7. Run `npm install` and `npm run dev`.

## Security notes
- Keep the anon key public only with RLS enabled on all application tables.
- Never put a service-role/secret key in a `NEXT_PUBLIC_*` variable, commit it, or send it in chat.
- The `create_household` function creates the household and owner membership atomically.
- `has_household_role` and `can_view_profile` use SECURITY DEFINER to avoid recursive membership-policy checks. Execute rights are restricted to authenticated users.
- Email delivery, production redirects, backups, and an independent RLS/security review remain launch requirements.
