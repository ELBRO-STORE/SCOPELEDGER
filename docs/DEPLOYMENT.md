# Supabase and Vercel deployment guide

## Supabase

1. Create a Supabase project in your chosen region.
2. Apply every SQL migration in `supabase/migrations` in filename order. Review them first; database migrations are not reversible automatically.
3. In Auth settings, enable email/password, configure production Site URL and allow `https://YOUR_DOMAIN/auth/callback` plus the password reset callback path.
4. Configure SMTP/email verification and recovery templates. Use production email delivery before inviting real clients.
5. Check that the `change-attachments` bucket is private and has the expected 10 MiB limit and MIME allowlist.
6. Copy the project URL and anon/publishable key into the deployment environment. Do not expose the service role key to the browser.
7. Use a separate Supabase project for development and staging. Exercise RLS with separate owner/admin/member accounts and more than one organization before production.

## Vercel

1. Import this repository after installing dependencies and running all checks locally/CI.
2. Set `NEXT_PUBLIC_APP_URL`, `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` for the correct environments. Add `OPENROUTER_API_KEY` only if AI drafting is enabled.
3. Set the Supabase production URL allowlist and auth email redirects to the exact deployed domain.
4. Use `npm run build` as the build command. Vercel detects the Next.js framework and supplies the runtime.
5. Verify login, recovery, tenant boundaries, portal expiration/revocation, approval immutability and exports in staging.
6. Configure operational alerts, database backups and a tested restore process before inviting customers.

No project is deployed by this repository setup. Payment products/webhooks and paid resources are not created.
