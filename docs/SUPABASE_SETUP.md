# Supabase setup

1. Create a Supabase project.
2. Run these migrations in order in the Supabase SQL Editor (or apply them with the Supabase CLI):
   - `20261217000100_initial_schema.sql`
   - `20261217000101_harden_table_grants.sql`
   - `20261217000102_recipe_management.sql`
   - `20261217000103_meal_planner_rpc.sql`
   - `20261217000104_pantry_items.sql`
   - `20261217000105_shopping_lists.sql`
   - `20261217000106_household_dietary_preferences.sql`
3. Under Project Settings → API, copy the Project URL and the publishable key. The legacy anon key is accepted by the app as a fallback.
4. Copy `.env.example` to `.env.local` and set `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, and `NEXT_PUBLIC_SITE_URL=http://localhost:3000`.
5. Under Authentication → URL Configuration, set the Site URL to `http://localhost:3000` and add `http://localhost:3000/auth/callback` and `http://localhost:3000/auth/callback?next=/reset-password` to allowed redirects. Add your production domain before deployment.
6. Enable email/password under Authentication → Providers → Email. Configure verified SMTP for production.
7. Run `npm install` and `npm run dev`.

## Security notes
- Supabase publishable keys are designed for client application use; database RLS must remain enabled.
- Never put a service-role/secret key in a `NEXT_PUBLIC_*` variable, commit it, or send it in chat.
- `create_household` creates the household and owner membership atomically.
- `save_recipe` writes a recipe and its ingredient rows in one transaction.
- `set_meal_plan_item` checks household membership, Monday-based week boundaries, slot type and recipe/household consistency.
- Pantry data is protected by household membership RLS; all CRUD actions scope queries to the active household.
- Household dietary preferences are shared with members; only owners/admins may edit them. Allergy exclusions are stored separately from disliked ingredients.
- Shopping lists are household/week scoped. Generation scales quantities by servings, groups only matching normalized ingredients and units, preserves manual entries and checked states, and avoids unit conversions. Writes use security-checked RPCs.
- CI applies every migration to PostgreSQL 16 with a minimal Auth compatibility harness and exercises key RPCs and cross-household RLS boundaries. This is a strong regression test, but it does not replace validation against a real Supabase project.
- Email delivery, production redirects, backups, and an independent security review remain launch requirements.
