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
- Household membership rows cannot be written directly by authenticated clients; creation and invitation acceptance use checked database procedures.
- Household-scoped recipe CRUD with structured ingredients and transactional writes.
- Weekly meal planner backed by PostgreSQL with automatic filling of open slots.
- Rules-based generation requires all saved household dietary tags, text-matches recorded ingredient exclusions (including simple singular/plural forms), avoids repeats until candidates are exhausted, and preserves existing slots.
- The database revalidates every generated and manually assigned recipe; generated weekly slots are inserted atomically.
- Pantry CRUD with quantities, units, storage locations and expiration dates.
- Weekly shopping lists with manual items, purchase check-offs, and recipe-derived ingredient aggregation scaled by planned servings.
- Household-wide dietary patterns, allergy exclusions and disliked ingredients with owner/admin edit permissions.
- Live dashboard counts for planned meals, recipes, pantry inventory and unchecked shopping items.
- PWA manifest, app icons, static-asset cache and offline fallback; private pages and API responses are not cached.
- CI checks for TypeScript, ESLint, PostgreSQL statement syntax, migration execution, RPC/RLS smoke tests and production build.

## Product principles
- Household membership is the collaboration and data-ownership boundary.
- Allergies are hard exclusions; AI recommendations can never override them.
- Text matching only checks words stored in recipe ingredients. It cannot identify synonyms, hidden ingredients, substitutions or cross-contact; always inspect packaging and recipe details.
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
The repository's CI runs migrations and key RLS/RPC tests against isolated PostgreSQL 16. A live Supabase project has not been configured or independently security-reviewed. Invitation links must currently be shared manually; no transactional email provider is connected. The current UI selects a single household membership for requests, so joining a second household is blocked until an active-household switcher is implemented. A real nutrition data provider, AI-assisted recommendations, production monitoring, backups, legal/privacy policies, recipe licensing and native-app delivery remain future milestones. Meal generation is rules-based, not an LLM output.
