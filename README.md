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

## Current implementation
- Responsive dashboard prototype with clearly labeled sample content.
- Supabase SSR/browser clients and auth-session refresh proxy.
- Email/password sign-up, sign-in, sign-out, and email confirmation callback.
- Household onboarding backed by an atomic database function.
- PostgreSQL schema and RLS policies for profiles, households, recipes, ingredients, meal plans, and plan items.

Authentication and persistence require a Supabase project and the steps in [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md). Dashboard counts and recipe cards remain sample data; recipe CRUD and live planning are next.

## Local development
Requirements: Node.js 20.9+.

```bash
npm install
cp .env.example .env.local
# Add the Supabase URL, anon key, and site URL described in docs/SUPABASE_SETUP.md
npm run dev
```

See [docs/PRODUCT_ARCHITECTURE.md](docs/PRODUCT_ARCHITECTURE.md) for product decisions.
