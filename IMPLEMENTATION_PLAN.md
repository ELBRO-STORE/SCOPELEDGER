# Implementation plan

| Phase | Scope | State |
| --- | --- | --- |
| 1 | Inspect and initialize application | Source initialized; environment inspected |
| 2 | Architecture and database migrations | Core tenant schema, RLS and triggers written; SQL not applied to a live Supabase project |
| 3 | Authentication and multi-tenancy | Supabase email/password, verification callback, reset, protected `/app`, signup organization trigger; invite/member UI incomplete |
| 4 | Clients and projects | Create/search/archive clients, create/list/status/deadline projects, budgets and pricing; editing other project fields incomplete |
| 5 | Scopes and versioning | Scope builder, deliverables/exclusions/payment terms/revision limit, version history and approved snapshot guard; milestones schema present, editor/comparison UI incomplete |
| 6 | Client portal and approvals | Hashed expiring/revocable tokens, secure scoped view, scope approval, decision hash and history; approval flow needs live database verification |
| 7 | Change requests and orders | Portal submission with optional validated attachments, team review, pricing, deadline impact and database-guarded client approve/reject; direct staff updates are column-limited and decision hashes bind displayed order terms in source. Migration not live-verified |
| 8 | Revision and goodwill tracking | Atomic revision inclusion/excess calculation and goodwill value logging |
| 9 | Dashboard, reports and exports | Dashboard and financial summary; CSV/PDF export routes implemented; no end-to-end verification |
| 10 | AI and licensing | Optional OpenRouter with local fallback; plan caps and hashed lifetime license activation. Provider-backed billing, key issuance/admin and full AI classification remain incomplete |
| 11 | Website and polish | Landing, pricing, FAQ, contact, legal draft pages and responsive design tokens |
| 12 | Tests, security review and release | Local typecheck, lint, unit tests and production build pass; Supabase/RLS and Playwright verification remain outstanding. No production release claim |

## Known product gaps

- No team invitation, member administration or organization profile editor yet.
- The `client` membership role is deliberately excluded from organization-wide RLS. Project-scoped access uses invitation links; a client-authenticated account experience is not implemented.
- No task assignment/member UI, revision event editing, or attachment malware scanning. Tasks, milestones, scope comparison, portal attachment uploads and staff signed downloads are implemented.
- No payment integration, webhook verification, license issuance interface, or license administration console.
- PDF export is a compact generated project/scope summary, not a paginated financial statement.
- Terms and privacy pages are draft copy and need business/legal review.
- RLS and migration behavior have not been exercised against a Supabase instance.
