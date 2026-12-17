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

## Implemented
- Supabase authentication and household onboarding.
- Household-scoped recipe create/edit/delete and transactional ingredient writes.
- Weekly meal planner backed by PostgreSQL, with a validated server RPC.
- Household pantry CRUD with stock quantity, unit, location and expiry date.
- Weekly shopping lists with manual additions and recipe-derived ingredient aggregation; quantities are scaled by planned servings and units are never silently converted.
- CI for TypeScript, ESLint and production build.

## Security and product constraints
1. All household-owned data is protected by membership RLS.
2. Server actions re-check the signed-in user and household; the client never supplies trusted household identity.
3. Membership roles and invitations are not writable through ordinary client table operations.
4. Allergies are hard exclusions; AI must never override them.
5. Nutrition values are labeled estimates unless quantities and trusted data support accuracy.
6. Grocery calculations are deterministic; never guess unsafe unit conversions.
7. Never expose service-role credentials in browser code or source control.

## Next milestones
1. Add household invitations and member management.
2. Add dietary profiles, allergy handling and nutrition provider integration.
3. Add AI-assisted plans with server-side constraint validation and user review.
4. Production release: accessibility, security review, monitoring, backups, privacy/terms, recipe licensing and native-app planning.

## Current limitations
The dashboard summary and recipe suggestions remain sample data. Supabase credentials and ordered migrations are required for live account and database behavior. No live multi-household RLS test or production readiness review has been completed.
