# MealWise v2 — Product and Architecture Decisions

## Product decisions
- Audience: general households and fitness/nutrition-focused users.
- Launch model: free; no payment gates or subscription entitlements in v1.
- Platforms: responsive web and installable PWA first; native iOS/Android clients later.
- Household is the collaboration and data-ownership boundary.

## Stack
- Next.js App Router, React, TypeScript.
- Tailwind CSS and accessible UI primitives.
- Supabase Auth, PostgreSQL, Storage and Row Level Security.
- Expo / React Native for native clients when core workflows stabilize.

## Security and product constraints
1. UI components do not query database tables directly.
2. Every household-owned record is protected by membership RLS.
3. Allergies are hard exclusions; AI must never override them.
4. Nutrition values are labeled estimated unless quantities and trusted data support accuracy.
5. Recipe imports preserve attribution and source URL; verify source terms before launch.
6. Grocery calculations are deterministic; never guess unsafe unit conversions.
7. Never expose service-role credentials in browser code or source control.
8. Membership roles and invitations must use server-validated RPCs, not open table mutations.

## Implemented foundation
- Supabase SSR/browser client factories, refresh proxy and email/password auth.
- Atomic household creation with owner membership.
- Household-scoped recipe create/edit/delete; recipe + ingredient writes are transactional.
- Database-backed weekly meal slots with deterministic Monday-to-Sunday boundaries.
- RLS for profile, household, recipe and meal-planning data.

## Next milestones
1. Verify migrations and RLS with two independent test households/users.
2. Add household invitations and member management.
3. Build pantry, expiration alerts and shared shopping lists.
4. Add dietary profiles, allergy handling and nutrition provider integration.
5. Add AI-assisted plans with server-side constraint validation and user review.
6. Production release: accessibility, security review, monitoring, backups, privacy/terms, recipe licensing and native-app planning.

## Current limitations
Dashboard statistics and recipe previews remain sample data. All live flows require a configured Supabase project and ordered migrations. No production build or live database/RLS test has been run in this environment.
