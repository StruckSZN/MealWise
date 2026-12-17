# MealWise v2

A free, household-first meal planning product for everyday households and fitness/nutrition-focused users. Responsive web application first, with an installable PWA shell; native iOS/Android clients are planned after the core workflows stabilize.

## Stack
- Next.js App Router, React, TypeScript
- Tailwind CSS and accessible UI primitives
- Supabase Auth, PostgreSQL, Storage, Row Level Security
- Expo / React Native planned for native mobile clients

## Implemented foundation
- Email/password sign-up, sign-in, sign-out, email confirmation and password reset flows.
- Household onboarding backed by an atomic PostgreSQL function.
- Household-scoped recipe library with create, edit, delete and structured ingredient rows.
- Transactional recipe saves and a database-backed weekly meal planner.
- Household pantry CRUD with quantities, units, storage locations and expiration dates.
- Weekly shopping lists with manual items, purchase check-offs, and ingredient aggregation from planned recipes using serving-scaled quantities.
- Household-wide dietary patterns, allergy exclusions, and disliked ingredients with owner/admin edit permissions.
- Live dashboard counts for this week’s planned meals, household recipes, pantry inventory, and unchecked shopping items.
- PWA manifest, MealWise app icons, static-asset cache and offline fallback page.
- Service worker deliberately does not cache authenticated HTML, household data or API responses.
- CI checks for TypeScript, ESLint, PostgreSQL statement syntax, live migration execution, key RLS/RPC smoke tests and production build.

## Product principles
- Household membership is the collaboration and data-ownership boundary.
- Allergies are hard exclusions; AI recommendations can never override them.
- Nutrition is estimated unless supported by verified quantities and a trusted data provider.
- Grocery quantities use deterministic calculations; unsafe unit conversions are never guessed.
- The initial product is free. No subscription gates or payment processing in v1.

## Setup
Authentication and persistence require a Supabase project. Follow [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md) and apply all migrations in order before using the app.

```bash
npm install
cp .env.example .env.local
# Add Supabase URL, publishable key and local site URL
npm run dev
```

## Not production-ready yet
The dashboard meal grid, expiring pantry list, and recent recipe panel now use household database records. PWA support currently provides an installable shell and a privacy-conscious offline fallback; it does not sync private data offline. CI executes all migrations on PostgreSQL 16 and exercises key RPC and multi-household RLS paths with a minimal Supabase Auth compatibility harness. A separate live Supabase project configuration and production security review are still required. Household invitations, nutrition integrations, AI meal planning, production monitoring, backups, legal/privacy policies, recipe licensing and native-app delivery remain future milestones.
