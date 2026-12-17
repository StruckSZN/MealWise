# MealWise v2 — Product and Architecture Decisions

## Product decisions
- Audience: general households and fitness/nutrition-focused users.
- Launch business model: free. No payment gates or subscription entitlements in v1.
- Platforms: responsive web and installable PWA first; native iOS/Android clients later.
- Household is the primary collaboration boundary. Users have individual accounts and join households.

## Stack
- Next.js App Router, React, TypeScript.
- Tailwind CSS and accessible component primitives.
- Supabase Auth, PostgreSQL, Storage.
- Row Level Security (RLS) for tenant isolation.
- Expo / React Native for native clients when core workflows stabilize.

## Non-negotiable design constraints
1. UI components never query database tables directly.
2. Every household-owned row is secured by household membership RLS, directly or through a parent relation.
3. Allergies are hard exclusions. Ranking and AI must never override allergy constraints.
4. Nutrition is labeled estimated unless ingredient quantities and trusted nutrition data support a reliable calculation.
5. Recipe imports preserve source attribution and URL; verify commercial-use terms before public release.
6. Grocery math is deterministic. Scale quantities by servings; convert units only when safe; never guess a conversion.
7. Do not add subscription/paywall logic to v1.

## Migration
- Keep the original WinForms project untouched.
- Rebuild in this repository.
- Map legacy SQL Server data to PostgreSQL UUID records only after reviewed export and dry run.
- Preserve legacy source IDs where available for deduplication.

## Milestones
1. Foundation: design system, authentication, household onboarding, RLS policies and tests.
2. Core workflows: recipe CRUD/import, ingredients, weekly meal planning.
3. Household operations: pantry, expiration/low-stock, shared shopping list.
4. Personalization: dietary profile, nutrition provider, deterministic recommendations.
5. Intelligence: AI-assisted plans with server-side constraint validation and user review.
6. Release: PWA/offline strategy, accessibility, security review, observability, backups, privacy policy, terms, source licensing and native-app planning.

## Current status
The first dashboard is a visual prototype using sample data. Authentication, persistence, API integrations and live calculations are not connected yet. Treat migrations as a starting point requiring review and testing before production.
