# Changelog

# Engineering audit and release blockers — 2026-12-11

- Fixed TypeScript build errors involving route-group aliases, a missing Zod import, a missing portal action import, and scope library row typing.
- Updated ESLint to use the installed Next.js flat configs; lint now exits successfully with warnings only.
- Added a forward SQL migration that restricts direct staff updates to workflow metadata, protects submitted request content and tenant identity, and constrains request status transitions.
- Updated staff and portal change-order decision digests to include all displayed order terms, including `details`.
- Verified local dependency inventory, typecheck, lint, unit tests (4 passing) and production build. Database migration/RLS verification remains blocked by the lack of a configured Supabase project and SQL client.
- No migration was applied, and no deployment or external account change was made.

## 0.1.0 — 2026-12-11

- Initialized Next.js App Router, strict TypeScript, Tailwind CSS, Zod, React Hook Form, Supabase SSR, Vitest and Playwright configuration.
- Added public landing, pricing, FAQ, contact, privacy and terms pages.
- Added Supabase auth flows, tenant schema, row-level policies, audit records and security triggers.
- Added client/project management, scope snapshots, project portal invitations, scope approval, change requests/orders, revision and goodwill tracking.
- Added dashboard/report views, CSV export, compact PDF report generation and optional AI draft fallback.
- Added setup, deployment, architecture, status and security documentation.
- At initial setup, dependency installation and verification were blocked by registry network policy. For current local dependency and check results, see `TEST_REPORT.md`.
