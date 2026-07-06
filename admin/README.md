# StayNa Admin

Owner-management web app for StayNa. A super-admin signs in here to create
and edit owner accounts, hand over their one-time credentials, reset
passwords, suspend/reactivate owners, and manage subscriptions (tier +
offline paid-through, including upgrade requests). For support it also gets a
**read-only drill-down** into an owner's data: houses → rooms → tenancies, a
payments summary, and a tenancy statement-of-account viewer. Every mutating
action is recorded in an audit log viewable in the console.

- **Stack:** Next.js (App Router) + TypeScript + Tailwind + shadcn/ui.
- **Auth:** a Backend-for-Frontend (BFF). The browser talks only to this app's
  own `/api/*` routes; those route handlers call the NestJS API server-side and
  keep the JWT in `httpOnly` cookies (refresh-on-401 rotation). No token ever
  reaches client JS, and the API base URL is server-only. Mutating `/api/*`
  calls also get a same-origin `Origin` check as a CSRF second layer.
- Requires the API to have the `ADMIN` role (see the backend's `create-admin`).

## Local development

```bash
cp .env.local.example .env.local      # set API_BASE_URL to your running API
npm install
npm run dev                            # http://localhost:3000
```

`API_BASE_URL` points at the NestJS API (e.g. `http://127.0.0.1:3001` locally,
`https://stayna.devmarl.tech` in production). It is **server-side only** — never
prefixed with `NEXT_PUBLIC_`. Dev falls back to `http://127.0.0.1:3001`; in
production a missing `API_BASE_URL` fails hard at first use instead of
silently proxying to localhost.

You need an admin account in that API's database. Create one with the backend:

```bash
# in ../backend (local) — or in the prod container, see DEPLOY.md
npm run create-admin -- admin@example.com 'a-strong-password' 'Your Name'
```

## Deploy to Vercel

1. **New Project** → import `github.com/mrl-barua/StayNa`.
2. **Root Directory:** `admin` (so Vercel builds only this app).
3. Framework preset **Next.js** (build `next build`, output auto).
4. **Environment Variable:** `API_BASE_URL = https://stayna.devmarl.tech`
   (Production; add a Preview value too if you use preview deploys).
5. Deploy. Use the generated `*.vercel.app` URL, or attach a custom domain
   (e.g. `admin.devmarl.tech`) later in Project → Domains.

The API already allows CORS, but with the BFF the browser only calls
same-origin `/api/*`, so cross-origin isn't even in play.

## Structure

```
app/
  login/                     login screen
  owners/                    dashboard: KPIs, upgrade requests, owners table
  owners/[id]/               owner drill-down (read-only data + row actions)
  audit-logs/                audit-log viewer
  api/
    auth/{login,logout}/     BFF: sets/clears the session cookies
    owners/...               BFF: list/create/edit, activate/deactivate,
                             reset-password, subscription, detail, overdue
    upgrade-requests/...     BFF: list + mark handled
    tenancies/[id]/soa/      BFF: statement-of-account for support
    audit-logs/              BFF: audit-log list
components/                  UI (shadcn/ui) + feature components
lib/api.ts                   server-side proxy + cookie/session helpers
lib/client-fetch.ts          browser fetch helper (errors + 401 → /login)
lib/constants.ts             cookie names (shared with middleware)
middleware.ts                gates pages (not /api) on session presence
```
