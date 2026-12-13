# Security audit checklist

Audit date: 2026-12-11. This is a source review plus local build/test run. Migrations were not applied and no live penetration test or RLS verification was possible.

Task 02 environment inspection also found Docker/Docker Desktop, Supabase CLI and `psql` unavailable. The local Supabase stack could not be started; no database security test ran. The migration and Supabase role/schema inventory is documented in `TEST_REPORT.md`.

## Source controls observed

- Protected workspace data access uses Supabase SSR sessions and organization-filtered queries; migrations enable RLS on application tables.
- Membership helper functions use a fixed search path and `SECURITY DEFINER`; membership role triggers restrict role changes and protect the final owner.
- Project/client, project/request, request/order and project-record tenant equality are checked in database triggers.
- Portal tokens are cryptographically random, stored as SHA-256 digests, expiring and revocable. Portal RPCs check token and invited email before recording decisions.
- Scope approvals and terminal change-order terms/decisions have database guards and decision hashes.
- Attachment storage is private, with bucket MIME/size caps and signature checks in the portal upload action.
- Lifetime license activation uses a server-only service key and an RPC restricted to `service_role`; plan values are not accepted as browser-side payment proof.
- AI provider key and service role key are server-only environment variables in source configuration.

These controls have not been validated against a running database or deployment.

## Findings addressed in source

1. **Staff change-request updates (previously high):** migration `202612110005_change_request_security.sql` revokes table-wide `UPDATE` from `authenticated` and grants only `status`, `reviewed_by`, `reviewed_at`, and `updated_at`. A trigger makes submitted content and tenant identity immutable, constrains status transitions, requires staff attribution, and prevents review metadata-only edits. The `SECURITY DEFINER` staff and portal decision RPCs remain the intended route for order decisions. Source-level fix only; migration/grants were not executed against Supabase.
2. **Change-order decision digest (previously medium):** staff and portal decision routines hash JSONB containing order/request IDs, price, estimated hours, deadline impact, `details`, decision and actor/signer evidence. The displayed free-text terms are now bound into the digest. Source-level fix only; database behavior has not been tested.

## Unresolved security issues

- **Medium — public bearer portal and anonymous submission have no rate limits.** Token lookup, approval/request submission and the AI endpoint have no application-level throttling. A leaked portal URL authorizes access until expiry/revocation, and anonymous requests can be automated.
- **Medium — uploaded attachments are not malware scanned.** Size, declared MIME and file signatures are checked, but polyglot/malformed or malicious documents are not inspected by AV/content-disarm tooling.
- **Low — audit log append policy permits caller-authored records.** Authenticated members can append arbitrary action/entity/metadata for their organization and actor ID. Do not use these rows as independently trusted evidence without constraining event creation to trusted RPCs.

Severity is an engineering assessment from source inspection, not a tested exploit rating.

## Unresolved / not live-verified

- Migration syntax and trigger ordering; exact column grants and RLS behavior on the target Supabase/PostgreSQL version.
- Tenant separation across multiple organizations and owner/admin/member/client roles.
- All Task 02 checks for request column permissions, status transitions, portal project scope and decision hash contents. These remain source-level expectations, not test results, because no isolated database runtime was available.
- Concurrent approval/version and token revocation edge cases.
- Deployment auth redirect, SMTP, CAPTCHA/rate limiting, storage policies, backups, logs and secrets configuration.
- No payment provider or signed webhook verification exists. Never interpret plan labels or lifetime-license entry as proof of payment.
- No team invitation or member administration workflow exists; database membership policy alone is not a usable invitation process.
- AI output is free-form draft text, not full validated classification; provider requests have no rate limit.
- No live test established whether service-role secrets, storage, signed links or operational logs are configured correctly.

## Release gates

- [ ] Apply migrations to a disposable Supabase instance; verify restricted change-request updates and valid transitions with direct API attempts.
- [ ] Confirm both staff and portal decision hashes bind `details` and all other displayed terms in database-backed tests.
- [ ] Add request/AI/token rate limits and alerting.
- [ ] Integrate malware scanning and define fail-closed behavior.
- [ ] Exercise migrations and RLS with separate tenant accounts in disposable Supabase.
- [ ] Complete team, payment webhook and operational secret configuration reviews.
- [ ] Run Playwright and release checks in the appropriate environment.

This checklist is not a penetration test, legal review or compliance certification.
