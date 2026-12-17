# MealWise v2

A free, household-first meal planning product for everyday households and fitness/nutrition-focused users. Responsive web application first, with an installable PWA shell; native iOS/Android clients are planned after the core workflows stabilize.

## Stack
- Next.js App Router, React, TypeScript
- Tailwind CSS and accessible UI primitives
- Supabase Auth, PostgreSQL, Storage, Row Level Security
- Expo / React Native planned for native mobile clients

## Implemented
- Email/password sign-up, sign-in, sign-out, email confirmation and password reset.
- Household onboarding and owner/admin-generated invitation links.
- Invitation tokens are random, stored only as SHA-256 hashes, expire after seven days, and can be revoked.
- Invite acceptance requires a signed-in account whose confirmed email matches the invitation.
- Household-scoped recipe CRUD with structured ingredients and transactional writes.
- Weekly meal planner backed by PostgreSQL.
- Pantry CRUD with quantities, units, storage locations and expiration dates.
- Weekly shopping lists with manual items, purchase check-offs, and recipe-derived ingredient aggregation scaled by planned servings.
- Household-wide dietary patterns, allergy exclusions and disliked ingredients with owner/admin edit permissions.
- Live dashboard counts for planned meals, recipes, pantry inventory and unchecked shopping items.
- PWA manifest, app icons, static-asset cache and offline fallback; private pages and API responses are not cached.
- CI checks for TypeScript, ESLint, PostgreSQL statement syntax, migration execution, RPC/RLS smoke tests and production build.

## Product principles
- Household membership is the collaboration and data-ownership boundary.
- Allergies are hard exclusions; AI recommendations can never override them.
- Nutrition is estimated unless supported by verified quantities and trusted data.
- Grocery quantities use deterministic calculations; unsafe unit conversions are never guessed.
- The initial product is free. No subscription gates or payment processing in v1.

## Setup
Authentication and persistence require a Supabase project. Follow [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md), apply every migration in order, and configure email confirmation before inviting members.

```bash
npm install
cp .env.example .env.local
# Add Supabase URL, publishable key and local site URL
npm run dev
```

## Not production-ready yet
The repository's CI passes isolated PostgreSQL migration and RLS/RPC tests, but no live Supabase project has been configured or independently security-reviewed. Invitation links are currently generated for the owner/admin to share manually; no email delivery provider is connected. The current server actions select the first household membership, so accepting an invitation to a second household is deliberately blocked until household switching is implemented. Nutrition integrations, AI meal generation, production monitoring, backups, legal/privacy policies, recipe licensing and native-app delivery remain future milestones.
