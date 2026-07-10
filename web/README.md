# StayNa — Marketing Landing (`web/`)

Marketing site for StayNa, the boarding-house management product.
Independent Next.js app (mirrors `admin/`), deployable to Vercel on its own.

- **Stack:** Next.js 14 (App Router) · TypeScript · Tailwind CSS 3.4 · framer-motion · Radix Accordion · lucide-react
- **Design:** warm-minimal light theme, brand tokens centralized in `lib/brand.ts`,
  Fraunces (display) + Inter (body) self-hosted via `next/font`.
- **Primary CTA:** "Request access" → `POST /api/waitlist`.

## Pages & routes

| Route | What it is |
| --- | --- |
| `/` | Landing page (hero, problem, features, how-it-works, owners/tenants, ₱ pricing, FAQ, waitlist CTA) + JSON-LD |
| `/download` | Invite-only APK install guide (StayNa isn't on an app store yet) |
| `/privacy`, `/terms` | Legal pages |
| `/api/waitlist` | Waitlist endpoint (POST only, see below) |
| `/robots.txt`, `/sitemap.xml`, `/manifest.webmanifest` | Generated from `app/robots.ts` / `sitemap.ts` / `manifest.ts` |
| 404 | Branded not-found page (`app/not-found.tsx`) |

Also generated: OG/Twitter card (`app/opengraph-image.tsx`, edge `ImageResponse`
rendered with vendored Fraunces 700 + Inter 400 TTFs from `assets/fonts/`),
favicon (`app/icon.png`, 48×48) and apple-touch icon (`app/apple-icon.png`, full-res).

## SEO & analytics

- **JSON-LD** on `/`: `Organization`, `SoftwareApplication` (offers built from the
  visible pricing tiers), and `FAQPage` (built from the visible FAQ data) — structured
  data can't drift from the copy.
- **Vercel Web Analytics** (`@vercel/analytics`) — cookie-free; a no-op until
  enabled for the project in the Vercel dashboard.
- Canonical URLs, OpenGraph/Twitter metadata, and sitemap all derive from
  `SITE_URL` in `lib/brand.ts`.

## Waitlist pipeline (`POST /api/waitlist`)

Node runtime route. In order:

1. **Per-IP rate limit** — in-memory sliding window, 5 requests / 10 min → `429`.
   (Per warm serverless instance; swap in a shared store if it must be airtight.)
2. **Honeypot** — a filled hidden `company` field returns `{ ok: true }` silently
   and delivers nothing.
3. **Validation + field caps** — name 2–100 chars, email regex + ≤254, houses
   required ≤60, message ≤2000. Failures → `422` with per-field `errors`.
4. **Persistence (best-effort)** — POSTs the lead to `${WAITLIST_API_URL}/waitlist`
   (the StayNa backend, server-to-server). Skipped if unset; never fails the request.
5. **Notification (best-effort)** — first configured option wins:
   - `WAITLIST_WEBHOOK_URL` — JSON POST to a Slack/Discord/Make/Zapier webhook.
   - `RESEND_API_KEY` + `WAITLIST_TO` — email via Resend (`WAITLIST_FROM` optional).
   - Neither set — `console.log`s the lead (dev default).

## Environment variables

All optional; copy `.env.example` → `.env.local` to configure.

| Var | Used in | Purpose |
| --- | --- | --- |
| `NEXT_PUBLIC_SITE_URL` | `lib/brand.ts` | Canonical origin (defaults to `https://stayna.app`) |
| `WAITLIST_API_URL` | `app/api/waitlist/route.ts` | Backend base URL for lead persistence |
| `WAITLIST_WEBHOOK_URL` | `app/api/waitlist/route.ts` | Webhook notification (takes priority) |
| `RESEND_API_KEY`, `WAITLIST_TO`, `WAITLIST_FROM` | `app/api/waitlist/route.ts` | Email notification via Resend |

## Local development

```bash
cd web
npm install
npm run dev        # http://localhost:3002 (admin uses 3000, API 3001)
```

## Build & deploy

```bash
npm run build      # lints as part of the build
npm start          # serves on :3002
```

Deploy as a Vercel project with **Root Directory = `web/`** (same pattern as
`admin/`); set the env vars above in the project settings.
