# StayNa Admin

Owner-management web app for StayNa. A super-admin signs in here to create
and edit owner accounts, hand over their one-time credentials, reset
passwords, suspend/reactivate owners, and manage subscriptions (tier +
offline paid-through, including upgrade requests). For support it also gets a
**read-only drill-down** into an owner's data: houses → rooms → tenancies, a
payments summary, a tenancy statement-of-account viewer, and an invite-code
lookup (with void for codes sent to the wrong person). Every mutating action
is recorded in an audit log viewable in the console.

## Admin accounts (development only)

The **Admins** nav item lists other `ADMIN`-role accounts and lets a signed-in
admin add, deactivate/reactivate, and reset the password of *other* admins —
the same one-time-password hand-over pattern as owner creation. An admin can
never act on their own row here (deactivate/reset-password on yourself is
rejected by the API with 409, and the row's actions are disabled client-side
too, marked "(you)"); to change your own password use the **Change password**
button in the sidebar instead. The very first admin account still has to be
bootstrapped with the backend CLI, since there's no admin session yet to sign
into this console:

```bash
# in ../backend
npm run create-admin -- admin@example.com 'a-strong-password' 'Your Name'
```

## Owner lifecycle: suspend-only (no delete)

Owner accounts can be **suspended and reactivated, never deleted** — neither
from this console nor from the API. An owner's houses, tenancies, bills,
payments, and audit-log entries form the tenants' financial history; deleting
the account would orphan those ledgers and break the audit trail. To off-board
an owner, suspend the account: login is blocked and live sessions die
immediately (the backend re-checks `active` on every request), while all
historical data stays intact for support, statements, and audits.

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
npm test                               # vitest unit tests (BFF auth logic)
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
  invites/                   invite-code lookup + void (support)
  audit-logs/                audit-log viewer
  admins/                    admin-account management (development only)
  api/
    auth/{login,logout}/     BFF: sets/clears the session cookies
    owners/...               BFF: list/create/edit, activate/deactivate,
                             reset-password, subscription, detail, overdue
    upgrade-requests/...     BFF: list + mark handled
    invite-codes/...         BFF: lookup by code + void (expire-now)
    tenancies/[id]/soa/      BFF: statement-of-account for support
    audit-logs/              BFF: audit-log list
    admins/...               BFF: list/create, activate/deactivate,
                             reset-password
components/                  UI (shadcn/ui) + feature components
lib/api.ts                   server-side proxy + cookie/session helpers
lib/client-fetch.ts          browser fetch helper (errors + 401 → /login)
lib/constants.ts             cookie names (shared with middleware)
middleware.ts                gates pages (not /api) on session presence
```
