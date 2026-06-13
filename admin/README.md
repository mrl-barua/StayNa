# StayNa Admin

Owner-management web app for StayNa. A super-admin signs in here to create
owner accounts, hand over their one-time credentials, reset passwords, and
suspend/reactivate owners. It manages owner **accounts only** — it never reads
an owner's operational data.

- **Stack:** Next.js (App Router) + TypeScript + Tailwind + shadcn/ui.
- **Auth:** a Backend-for-Frontend (BFF). The browser talks only to this app's
  own `/api/*` routes; those route handlers call the NestJS API server-side and
  keep the JWT in `httpOnly` cookies (refresh-on-401 rotation). No token ever
  reaches client JS, and the API base URL is server-only.
- Requires the API to have the `ADMIN` role (see the backend's `create-admin`).

## Local development

```bash
cp .env.local.example .env.local      # set API_BASE_URL to your running API
npm install
npm run dev                            # http://localhost:3000
```

`API_BASE_URL` points at the NestJS API (e.g. `http://127.0.0.1:3001` locally,
`https://stayna.devmarl.tech` in production). It is **server-side only** — never
prefixed with `NEXT_PUBLIC_`.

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
  login/                 login screen
  owners/                owners table (the dashboard)
  api/
    auth/{login,logout}/  BFF: sets/clears the session cookies
    owners/...            BFF: proxies admin endpoints with refresh-on-401
components/               UI (shadcn/ui) + feature components
lib/api.ts               server-side proxy + cookie/session helpers
lib/constants.ts         cookie names (shared with middleware)
middleware.ts            gates pages on session presence
```
