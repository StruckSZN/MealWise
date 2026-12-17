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
   - `20261217000107_household_invitations.sql`
   - `20261217000108_restrict_membership_dml.sql`
   - `20261217000109_meal_plan_generator.sql`
   - `20261217000110_enforce_single_household.sql`
3. Under Project Settings → API, copy the Project URL and the publishable key. The legacy anon key is accepted by the app as a fallback.
4. Copy `.env.example` to `.env.local` and set `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, and `NEXT_PUBLIC_SITE_URL=http://localhost:3000`.
5. Under Authentication → URL Configuration, set the Site URL to `http://localhost:3000` and add `http://localhost:3000/auth/callback**` to allowed redirects. The wildcard is needed because sign-up confirmation can return to a pending household invitation. Add the matching callback wildcard for your production domain too. Add your production domain before deployment.
6. Enable email/password under Authentication → Providers → Email. Keep email confirmation enabled. Configure verified SMTP for production.
7. Run `npm install` and `npm run dev`.

## Household invitations
- Owners and admins can generate an invitation link from Household settings and share it using their own messaging or email application.
- The link expires after seven days. Re-issuing a link for the same email invalidates the older pending link.
- The invitation can only be accepted by a signed-in account whose confirmed email exactly matches the invited email.
- Owners/admins can revoke pending invitations. The raw token is returned once to the UI; the database stores only its SHA-256 hash.
- The application currently supports one household membership per user in its UI flows. Joining an additional household is rejected until household switching is implemented.
- Invitation links are not emailed automatically yet; a transactional email provider must be selected and integrated before treating invites as a polished production workflow.

## Meal generation
- The planner's **Fill open slots** action is deterministic and only fills empty breakfast, lunch and dinner slots.
- It requires every selected household dietary tag to be present on the recipe.
- It checks ingredient text for saved allergens and disliked ingredients; simple singular/plural variants are matched.
- Existing meals are never overwritten, repeats are delayed until eligible recipes are exhausted, and the database inserts the batch atomically.
- Recipe ingredient wording cannot prove allergen safety. The matcher does not identify synonyms, hidden ingredients, substitutions, label warnings or cross-contact. Users must review the recipe and product labels.

## Security notes
- Supabase publishable keys are designed for client application use; database RLS must remain enabled.
- Never put a service-role/secret key in a `NEXT_PUBLIC_*` variable, commit it, or send it in chat.
- `create_household` creates the household and owner membership atomically.
- `save_recipe` writes a recipe and its ingredient rows in one transaction.
- `set_meal_plan_item` checks household membership, Monday-based week boundaries, slot type, recipe/household consistency and the current stored dietary exclusions.
- `fill_open_meal_slots` revalidates every candidate and writes the generated batch in one transaction.
- Pantry data is protected by household membership RLS; CRUD actions scope queries to the signed-in user's household.
- Household dietary preferences are shared with members; only owners/admins may edit them. Allergy exclusions are separate from disliked ingredients.
- Shopping lists are household/week scoped. Generation scales quantities by servings, groups only matching normalized ingredients and units, preserves manual entries and checked states, and avoids unit conversions. Writes use security-checked RPCs.
- Invitation RPCs are `SECURITY DEFINER`, verify the inviter's owner/admin role, store only token hashes, check email ownership and expiry, and block cross-household token reuse.
- Authenticated clients have SELECT-only access to household membership rows. Adding members must use the invite acceptance flow; membership leave, removal and role changes require separately reviewed RPCs.
- CI applies every migration to PostgreSQL 16 with a minimal Auth compatibility harness and exercises key RPCs and cross-household RLS boundaries. This is a regression test, not a substitute for validation against a real Supabase project.
- Email delivery, production redirects, backups, and an independent security review remain launch requirements.
