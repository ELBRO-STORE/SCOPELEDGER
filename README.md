# ScopeLedger

ScopeLedger is a multi-tenant project scope and change approval application built with Next.js App Router, React, TypeScript, Tailwind CSS v4 and Supabase.

## Current delivery state

This workspace contains a substantial source foundation and runnable application paths for authentication, organizations, clients, projects, scope versions, client portal approvals, change requests/orders, revision and goodwill tracking, and financial exports. **It is not a production release yet.** This environment could not access npm (`EACCES` to `registry.npmjs.org`), so dependencies could not be installed and TypeScript, Vitest, Playwright or production-build checks could not be executed. Read [PROJECT_STATUS.md](PROJECT_STATUS.md), [TEST_REPORT.md](TEST_REPORT.md), and [SECURITY_CHECKLIST.md](SECURITY_CHECKLIST.md) before using it.

## Requirements

- Node.js 20.9 or newer (Node 24 was available during initial inspection)
- npm 10 or newer
- A Supabase project for auth, PostgreSQL and private storage
- Optional OpenRouter API key for hosted AI drafts. Local drafting fallback works without it.

## Local setup

1. Copy `.env.example` to `.env.local` and fill in the Supabase project URL and anon key.
2. In the Supabase SQL editor, apply the files in `supabase/migrations` in numeric order (or install the Supabase CLI and run `supabase db push`).
3. Enable email/password auth and configure the site URL plus redirects for `http://localhost:3000/auth/callback` and `http://localhost:3000/reset-password`.
4. `npm install`
5. `npm run dev`

Without Supabase keys, public product pages work; authenticated flows show configuration errors. Never put a Supabase service role key in a `NEXT_PUBLIC_` variable.

## Environment variables

| Variable | Purpose |
| --- | --- |
| `NEXT_PUBLIC_APP_URL` | Canonical application URL and auth return URL |
| `NEXT_PUBLIC_SUPABASE_URL` | Supabase project URL |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Supabase publishable/anon key (RLS protected) |
| `SUPABASE_SERVICE_ROLE_KEY` | Server-only key needed for client portal attachment storage and lifetime license validation |
| `OPENROUTER_API_KEY` | Optional server-only AI provider key |
| `OPENROUTER_MODEL` | Optional OpenRouter model identifier |

## Routes

- `/` public landing page; `/pricing`, `/faq`, `/contact`, `/privacy`, `/terms`
- `/signup`, `/login`, `/forgot-password`, `/reset-password`
- `/app` workspace dashboard; clients, projects, reports, changes, revisions, goodwill, settings
- `/portal/[token]` restricted scope review, approval and change request portal
- `/api/reports.csv`, `/api/reports/[projectId].pdf`
- `/api/ai/scope-draft` authenticated optional AI draft endpoint

## Deployment

See [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) for Vercel and Supabase configuration. Do not enable a live billing flow until payment provider webhooks are implemented and verified server-side. Plan labels are not payment verification.

## Checks

```sh
npm run typecheck
npm run lint
npm run test
npm run test:e2e
npm run build
```

These commands are configured but have not passed in the current environment. The npm dependency installation was blocked by network policy.
