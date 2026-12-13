# Architecture

## Application

Next.js App Router separates public, auth, workspace and client-portal routes. Server Components load organization data through the cookie-bound Supabase SSR client. Server Actions validate mutations with Zod and rely on database RLS as the final authorization boundary. React Hook Form with Zod is used on the client creation form. Sensitive AI provider calls and invitation-token hashing run server-side.

## Tenant isolation

Organizations own clients, projects, scopes, change records, tasks, revisions, goodwill entries and audit records. Each authenticated workspace query carries an organization id and RLS validates membership. Security-definer helper functions avoid recursive membership policy checks. The `client` role cannot use tenant-wide access; portal tokens expose one project through narrow database RPCs.

Project/client, project/organization and request/order tenant relationships are checked in the database. Organization plan updates are unavailable to authenticated clients. Project limits are enforced by a row-locking database trigger. Change-order decisions are serialized in a transaction and bind an immutable SHA-256 evidence hash to the saved order terms.

Direct authenticated change-request updates are column-limited to workflow metadata. A database trigger protects submitted content and tenant identity and constrains staff status transitions. Staff and portal decision RPCs bind the change-order details, price, hours, deadline impact and decision evidence into the decision digest. Migration `202612110005_change_request_security.sql` contains the forward fix; it has not yet been applied or live-verified.

## Scope approval

Scope content is stored as numbered snapshots. Scope approval references one version and records signer, timestamp and a hash. A database trigger prevents update/delete of approved versions and approval records. Portal links contain 256-bit random material; the database stores only SHA-256 token digests. Link expiry and revocation are checked in the database on each read, submission and approval.

## Storage

The migration creates a private `change-attachments` bucket with a 10 MiB limit and a MIME allowlist. Client portal change requests accept PDF/JPEG/PNG/WebP files after size, browser MIME and file signature checks. Server-side storage uses the service role and files are exposed to staff only through short-lived signed URLs. Malware scanning is not included.

## Commercial system

Plan limits are centralized in `src/lib/plans.ts` and mirrored by a PostgreSQL active-project cap. A license key table stores hashes only; the application does not issue keys or accept client-side payment claims. There is intentionally no payment verifier until a provider integration and signed webhook handler exist.

## AI

`/api/ai/scope-draft` verifies the user and tenant project, validates the brief and calls OpenRouter only when a server-side key exists. Failures fall back to a local clearly labeled draft. The model is instructed not to invent prices or contractual commitments. Do not send regulated or confidential material without reviewing provider terms and configuring suitable controls.
