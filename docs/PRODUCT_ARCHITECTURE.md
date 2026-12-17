# MealWise v2 — Product and Architecture Decisions

## Product decisions
- Audience: general households and fitness/nutrition-focused users.
- Launch model: free; no payment gates or subscription entitlements in v1.
- Delivery: responsive web application and installable PWA shell first; native iOS/Android clients later.
- Household is the collaboration and data-ownership boundary.

## Stack
- Next.js App Router, React, TypeScript.
- Tailwind CSS and accessible component primitives.
- Supabase Auth, PostgreSQL, Storage and Row Level Security.
- Expo / React Native for native clients when core workflows stabilize.

## Implemented
- Supabase authentication, email confirmation, password recovery and household onboarding.
- Owner/admin-issued household invitation links, with seven-day expiry, single-use acceptance, revocation, hashed token storage and confirmed-email matching.
- Household membership is SELECT-only to authenticated clients; membership changes use reviewed SECURITY DEFINER workflows.
- Household-scoped recipe create/edit/delete and transactional ingredient writes.
- Weekly meal planner backed by PostgreSQL, with a validated server RPC.
- Rules-based weekly fill for open meal slots; selected dietary tags are required, recorded ingredients are checked against exclusions, repeats are delayed, and existing meals are preserved.
- The database rechecks recipe compatibility and commits generated slots atomically.
- Household pantry CRUD with stock quantity, unit, location and expiry date.
- Weekly shopping lists, manual additions, checked state and recipe-derived quantities scaled by planned servings.
- Household-wide dietary patterns, allergy exclusions and disliked ingredients, with owner/admin-only editing.
- Live dashboard counts for current-week meals, recipes, pantry inventory and unchecked shopping items.
- PWA manifest, branded icons, service-worker registration and offline fallback.
- CI type-check, ESLint, PostgreSQL migration execution, core RPC/RLS smoke tests and production build.

## Security and product constraints
1. All household-owned data is protected by membership RLS.
2. Server actions re-check the signed-in user and household; the client never supplies trusted household identity.
3. Membership role and ownership changes are not exposed as direct table writes.
4. Invitation tokens are generated server-side, returned only once, and persisted only as hashes.
5. Invitation acceptance checks the signed-in account's confirmed email, expiry and token state.
6. A user cannot join an additional household until the app supports explicit active-household selection.
7. Recipe eligibility requires all selected dietary tags and rejects matching ingredient exclusions, but text matching is not a guarantee of allergen safety.
8. AI must never override allergy exclusions; nutrition values are labeled estimates unless quantities and trusted data support accuracy.
9. Grocery calculations are deterministic; no unsupported unit conversions.
10. Never expose service-role credentials in browser code or source control.
11. Offline caching excludes private data by design.

## Next milestones
1. Add active-household selection and membership management, including leave/remove flows.
2. Integrate a transactional email provider for invitation delivery and email verification.
3. Add individual nutrition targets and a trusted nutrition data provider.
4. Add AI-assisted plan suggestions with server-side rule validation and user review.
5. Production release: accessibility, security review, monitoring, backups, privacy/terms and recipe licensing.
6. Native iOS/Android clients using the shared Supabase backend.

## Current limitations
No live Supabase project has been configured in this environment. CI executes migrations and exercises key database/RLS behavior against an isolated PostgreSQL 16 Auth test harness, but a real-project integration review is still required. Invitation links must currently be shared manually. The UI supports one household per user and blocks joining a second household until household switching is implemented. The PWA provides static asset caching and an offline fallback only; private user data is not synchronized offline. Text-based ingredient matching may miss synonyms, hidden ingredients and cross-contact. No nutrition provider or LLM meal generation is configured; production monitoring, backups, legal/privacy policies, recipe licensing and native app delivery remain incomplete.
