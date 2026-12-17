# MealWise v2

A free, household-first meal planning product for everyday households and fitness/nutrition-focused users. Web and installable PWA first; native iOS and Android clients are planned after the core workflows stabilize.

## Stack

- Next.js App Router, React, TypeScript
- Tailwind CSS and accessible UI primitives
- Supabase Auth, PostgreSQL, Storage, and Row Level Security
- Expo / React Native planned for native mobile clients

## Product principles

- Household membership is the collaboration and data-ownership boundary.
- Allergies are hard exclusions; AI recommendations can never override them.
- Nutrition values are estimates unless backed by verified ingredient quantities and a trusted data provider.
- Grocery-list quantities are calculated deterministically; unsafe unit conversions are not guessed.
- The initial product is free. No subscription gates or payment processing in v1.

## Repository status

This repository is the new v2 rebuild. The original C# WinForms school project remains separate and untouched. Initial source scaffolding is being committed in milestones; the first dashboard is a prototype and does not yet provide real authentication or persistence.

## Planned milestones

1. Foundation: design system, authentication, household onboarding, secure RLS policies, tests.
2. Core workflows: recipe CRUD/import, recipe ingredients, weekly meal planning.
3. Household operations: pantry quantities and expiry tracking, shared shopping list.
4. Personalization: dietary profiles, nutrition provider, deterministic recommendations.
5. Intelligence: AI-assisted plans with server-side constraint validation and user review.
6. Release: PWA/offline strategy, accessibility, security review, monitoring, backups, legal and recipe licensing review; then native mobile clients.

## Local development

Requirements: Node.js 20.9+.

```bash
npm install
cp .env.example .env.local
npm run dev
```

The UI prototype can render without Supabase credentials. Backend functionality will require a Supabase project and the environment variables documented in `.env.example`. Never expose a Supabase service-role key in client-side code.

See [docs/PRODUCT_ARCHITECTURE.md](docs/PRODUCT_ARCHITECTURE.md) for the architecture and migration strategy.
