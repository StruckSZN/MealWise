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

## Implemented foundation
- Supabase SSR/browser client factories and session refresh proxy.
- Email/password account flows and email confirmation callback.
- Atomic household creation with owner membership.
- Initial RLS-protected profiles, households, household members, recipes, recipe ingredients, meal plans and meal plan items.

## Next milestones
1. Apply and test the database migration; verify auth and RLS with two separate test households.
2. Build recipe CRUD and ingredient editor.
3. Replace sample planner with database-backed plans and meal slots.
4. Add pantry, expiration and shopping-list workflows.
5. Add household invitations and member management.
6. Add nutrition integrations and AI-assisted planning with server-side constraint validation.
7. Production release: accessibility, security review, monitoring, backups, privacy/terms, recipe licensing and native-app planning.

## Current limitation
The dashboard still uses sample data. Authentication and household persistence require a configured Supabase project and the migration to be applied. No live database/RLS test has been run in this environment.
