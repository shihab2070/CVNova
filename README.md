# CVNova

CVNova is a browser-based CV and career-document workspace built with HTML, CSS, JavaScript modules, Node.js and Supabase.

## Main areas

- CV and resume templates with English and Bangla content.
- Resume builder, AI CV workflow and PDF export.
- Cover letters and application-letter tools.
- Account registration, sign-in, profile and dashboard.
- Admin workspace for user access, requests, gallery, traffic and site content.
- Responsive layouts and Progressive Web App assets.

## Run locally

Requirements: Node.js 18 or newer.

```bash
npm install
npm start
```

The local server starts using `server.js`. Open the local URL printed in the terminal.

## Quality checks

```bash
npm test
```

The test suite checks local asset references, JavaScript syntax, PWA icons, server behavior, storage behavior and selected CV workflow invariants. GitHub Actions runs the test suite on supported Node.js versions for pushes and pull requests.

## Supabase

The client configuration is in `js/supabaseClient.js`. Configure the public Supabase project URL and publishable/anon key using the project's existing configuration flow. Never put a Supabase service-role key or other server secret in browser JavaScript or any `NEXT_PUBLIC_`/client-side setting.

Database scripts and migrations are in `supabase/`. Read `supabase/RUN-ORDER.md` before applying any legacy setup SQL. Prefer versioned files in `supabase/migrations/` for subsequent schema and policy changes. Review migrations before applying them to a production project.

## Deployment

The repository includes a Node server entry point and GitHub Pages support files. Choose the deployment target deliberately: features that require server routes or Supabase Edge Functions need a host that supports those services; GitHub Pages only serves static assets.

## Security

See [SECURITY.md](SECURITY.md) for reporting and deployment guidance.
