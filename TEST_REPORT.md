# Test and verification report

Date: 2026-12-11

## Task 02 — isolated Supabase security testing (blocked before execution)

### Environment inspection

- `Get-Command docker,supabase,psql` — no commands found.
- `docker --version` and `docker info` — failed because `docker` is not installed/on `PATH`.
- `supabase --version` — failed because the CLI is not installed/on `PATH`.
- `Get-Service com.docker.service` — no Docker service found; `C:\Program Files\Docker\Docker\Docker Desktop.exe` does not exist.
- The repository has only `supabase/config.toml` with a local project ID and local auth URLs. No project link or local database configuration is present.
- No production credentials or external database endpoints were read or used.

### Migration order

1. `202612110001_initial_schema.sql` — base enums, tenant/application tables, RLS policies, auth trigger and storage bucket/policies.
2. `202612110002_approval_rpcs.sql` — scope/version, portal, request submission and change-order decision RPCs.
3. `202612110003_tracking.sql` — revision tracking and lifetime license table/RPC grants.
4. `202612110004_security_limits.sql` — plan limits, membership and term guards, tenant triggers, attachment table/storage policies and service-role license activation.
5. `202612110005_change_request_security.sql` — restricted request update columns, request update guard and replacement decision RPCs binding `details` into hashes.

### Schema and role inventory from source

The migrations require Supabase-managed `auth.users`, `auth.uid()` and `auth.role()`, plus `storage.buckets`, `storage.objects` and `storage.foldername()`. The application schema includes `organizations`, `profiles`, `memberships`, `clients`, `projects`, `scope_documents`, `scope_versions`, `scope_approvals`, `portal_tokens`, `change_requests`, `change_orders`, `revision_events`, `goodwill_entries`, `project_tasks`, `audit_logs`, `license_keys` and `request_attachments`. `pgcrypto` supplies digest/hash and UUID functions; storage policies also rely on Supabase's `storage` schema.

The SQL grants and policies name Supabase API roles `anon`, `authenticated` and `service_role`; migrations also assume a privileged migration owner (normally `postgres`). Intended identity fixtures are two separate owners/admins/members in different organizations, an unauthorized authenticated identity, and an anonymous portal client using a scoped bearer token. These requirements were identified from source, not exercised.

### Outcome

Docker is required for the configured safe local Supabase stack and is absent. The Supabase CLI is also absent, and no usable `psql` executable exists. Therefore the local stack could not be started, no migrations were applied, and none of Task 02's database security tests ran or passed. Per the task's stop instruction, no substitute or remote database was used. Automated DB tests were not added because the environment could not safely create or run them against the intended Supabase services.

## Environment and dependencies

- `node --version` — passed; `v24.21.0`.
- `npm.cmd --version` — passed; `11.19.0`.
- `npm.cmd ls --depth=0` — exit 0; declared dependencies are installed. It reports five extraneous packages (`@emnapi/runtime`, `ajv`, `fast-uri`, `json-schema-traverse`, `require-from-string`).
- `package-lock.json` exists. No dependency installation or registry access was attempted because the declared packages are already available.
- `Get-Command psql,supabase` — neither database tool is installed. No Supabase project credentials were configured or inspected.

## Requested checks

| Command | Result |
| --- | --- |
| `npm.cmd run typecheck` | Passed (`tsc --noEmit`, exit 0), including a post-build rerun. |
| `npm.cmd run lint` | Passed (exit 0; 0 errors, 10 warnings). |
| `npm.cmd run test` | Passed: 1 file, 4 tests. Vitest printed a config-loader compatibility warning. |
| `npm.cmd run build` | Passed: optimized production build, TypeScript, and 27 static pages completed. |

The build normalized `compilerOptions.jsx` in `tsconfig.json` to `react-jsx`, which is the required Next.js automatic runtime setting.

Lint warnings are in `eslint.config.mjs`, `postcss.config.mjs`, `src/app/(workspace)/app/clients/new/page.tsx`, `src/app/(workspace)/app/page.tsx`, `src/app/(workspace)/app/projects/[id]/portal/actions.ts`, `src/app/(workspace)/app/settings/actions.ts`, `src/components/app-shell.tsx`, and `src/components/scope-comparison.tsx`. They concern anonymous default exports and unused imports/variables; no lint errors remain.

## Database/security verification

The change-request privilege and decision-hash fix is in migration `202612110005_change_request_security.sql`, with the original decision routines updated for fresh database installs. No migration was applied. SQL syntax, grants, RLS behavior, transition enforcement and tenant isolation have not been verified against PostgreSQL/Supabase because no SQL client or configured project was available. Do not treat source review as a live security test.

## Other checks

- Playwright/E2E was not requested for this task and was not run.
- No live Supabase/RLS checks, deployment checks, or external service calls were made.
- The project has no `.git` metadata in this workspace, so tracked/untracked change status could not be reported.
