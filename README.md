# MealWise v2

A free, household-first meal planning product for everyday households and fitness/nutrition-focused users. Responsive web and installable PWA first; native iOS and Android clients are planned after the core workflows stabilize.

## Stack
- Next.js App Router, React, TypeScript
- Tailwind CSS and accessible UI primitives
- Supabase Auth, PostgreSQL, Storage, Row Level Security
- Expo / React Native planned for native mobile clients

## Product principles
- Household membership is the collaboration and data-ownership boundary.
- Allergies are hard exclusions; AI recommendations can never override them.
- Nutrition is estimated unless supported by verified quantities and a trusted data provider.
- Grocery quantities use deterministic calculations; unsafe unit conversions are never guessed.
- The initial product is free. No subscription gates or payment processing in v1.

## Implemented foundation
- Email/password sign-up, sign-in, sign-out and email confirmation callback.
- Household onboarding backed by an atomic PostgreSQL function.
- Household-scoped recipe library with create, edit, delete and structured ingredient rows.
- Transactional recipe saves and a database-backed weekly meal planner.
- Row Level Security for profiles, households, household members, recipes, ingredients, meal plans and meal slots.
- Responsive dashboard with account context; dashboard metrics and sidebar preview cards are still sample data.

## Setup
Authentication and persistence require a Supabase project. Follow [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md) and apply all migrations in order before using the app.

```bash
npm install
cp .env.example .env.local
# Add Supabase URL, publishable key and local site URL
npm run dev
```

## Not production-ready yet
No build or live Supabase/RLS integration test has been run in this environment. Household invitations, pantry inventory, shared shopping lists, dietary profiles, nutrition provider integration, AI planning, monitoring, backups and production deployment remain future milestones.
