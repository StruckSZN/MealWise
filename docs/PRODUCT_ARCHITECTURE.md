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
- Supabase authentication, password recovery and household onboarding.
- Household-scoped recipe create/edit/delete and transactional ingredient writes.
- Weekly meal planner backed by PostgreSQL, with a validated server RPC.
- Household pantry CRUD with stock quantity, unit, location and expiry date.
- Weekly shopping lists, manual additions, checked state and recipe-derived quantities scaled by planned servings.
- Household-wide dietary patterns, allergy exclusions and disliked ingredients, with owner/admin-only editing.
- Live dashboard counts for current-week meals, recipes, pantry inventory and unchecked shopping items.
- PWA manifest, branded icons, service-worker registration and offline fallback.
- Service worker caches static same-origin assets only; it does not cache authenticated pages, household data or API responses.
- CI type-check, ESLint, PostgreSQL migration execution, core RPC/RLS smoke tests and production build.

## Security and product constraints
1. All household-owned data is protected by membership RLS.
2. Server actions re-check the signed-in user and household; the client never supplies trusted household identity.
3. Membership roles and invitations are not writable through ordinary client table operations.
4. Allergies are hard exclusions; AI must never override them.
5. Nutrition values are labeled estimates unless quantities and trusted data support accuracy.
6. Grocery calculations are deterministic; no unsupported unit conversions.
7. Never expose service-role credentials in browser code or source control.
8. Offline caching excludes private data by design.

## Next milestones
1. Apply migrations to a real Supabase project and test RLS with two independent users/households.
2. Add household invitations and member management.
3. Add individual nutrition targets and integrate a trusted nutrition data provider.
4. Add AI-assisted plans with server-side allergy/exclusion validation and user review.
5. Production release: accessibility, security review, monitoring, backups, privacy/terms and recipe licensing.
6. Native iOS/Android clients using the shared Supabase backend.

## Current limitations
The dashboard meal grid and recipe suggestions remain sample data. Supabase credentials and ordered migrations are required for live account and database behavior. The PWA provides static asset caching and an offline fallback only; it does not support offline synchronization of private user data. CI parses SQL statements but does not execute PL/pgSQL bodies, apply migrations or test live RLS behavior. No production readiness review has been completed.
