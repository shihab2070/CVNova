# Security policy

## Reporting a vulnerability

Please do not publish credentials, personal data, exploitable payloads or a working exploit in a public issue. Report suspected vulnerabilities privately to the repository maintainer through GitHub's private vulnerability reporting feature, if enabled. Include the affected page or component, impact, reproduction context and any suggested mitigation.

## Secrets and Supabase

- Never commit passwords, access tokens, private keys, service-role keys or database connection strings.
- Browser code may use only the project's public/publishable Supabase key. A service-role or secret key must remain on a trusted server.
- Enforce authorization in Postgres Row Level Security and server-side code; hiding an admin link in the UI is not access control.
- Do not use user-editable profile metadata as an authorization source.
- Keep production data and credentials out of screenshots, logs, test fixtures and issue reports.

## Changes to database security

Review every SQL migration before applying it to production. Verify RLS policies for anonymous and authenticated users, test both allowed and denied operations, and run Supabase security/performance checks after schema changes.

## Dependency and release hygiene

Keep dependencies minimal, review package updates, run `npm test` and inspect the deployment output before release.
