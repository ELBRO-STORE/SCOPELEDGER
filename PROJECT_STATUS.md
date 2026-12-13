# Project status

Updated: 2026-12-11

## Current state

ScopeLedger 0.1.0 remains the existing Next.js/Supabase multi-tenant project and scope workflow. This engineering audit fixed confirmed TypeScript, lint configuration, and change-request security issues without applying migrations or changing deployed services. A local production build and configured unit tests now pass. This is not production release certification.

## Verification state

- `npm.cmd ls --depth=0` passes; all declared dependencies are present in `node_modules`. Five extraneous packages were reported. `package-lock.json` is present. No install or network request was needed.
- `npm.cmd run typecheck` passes after the Next.js build's tsconfig normalization.
- `npm.cmd run lint` passes with 0 errors and 10 existing/style warnings.
- `npm.cmd run test` passes: 1 test file, 4 tests.
- `npm.cmd run build` passes; Next.js compiled, typechecked and generated all 27 static pages.
- SQL changes are source-reviewed only. No `psql` or Supabase CLI was available, and no Supabase project/credentials were configured. The new migration was not applied; RLS, grants and status transitions remain unverified at runtime.
- Task 02 isolated Supabase testing is blocked: Docker, Docker Desktop, Supabase CLI, and `psql` are unavailable. No migrations were applied and no database security tests ran. See the Task 02 section in [TEST_REPORT.md](TEST_REPORT.md).

See [TEST_REPORT.md](TEST_REPORT.md) for commands and output details.

## Verified by source inspection

- Authenticated staff now have update privileges only for change-request status and review metadata. A trigger protects submitted content, tenant references, review metadata, and allowed status transitions.
- Staff and portal change-order decision hashes now cover IDs, price, hours, deadline impact, `details`, decision, actor/signer and decision time using JSONB serialization.
- Existing portal, storage, tenant isolation and licensing controls remain source findings, not runtime verification. Attachments are not malware-scanned; no rate limiter was added.

## Remaining release blockers

1. Install/start Docker Desktop and install the Supabase CLI, then apply the migration chain only to a local Supabase stack and verify SQL validity, grants, status transitions and cross-tenant isolation with separate roles.
2. Run Playwright checks in an environment with the required browser installed.
3. Add rate limiting and abuse controls for public portal submissions and AI requests.
4. Add malware scanning and fail-closed behavior if scanning is required.
5. Add team invitations and member administration with owner/admin authorization.
6. Integrate a payment provider with verified signed webhooks before offering paid plans.
7. Complete structured AI classification and validate provider output against the scope schema.
8. Review legal, privacy, accessibility, email delivery and operational recovery requirements.

No deployment, GitHub push, paid resource, or external account change was initiated.
