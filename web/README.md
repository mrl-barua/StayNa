# StayNa — Marketing Landing (`web/`)

One-page marketing site for StayNa, the boarding-house management product.
Independent Next.js app (mirrors `admin/`), deployable to Vercel on its own.

- **Stack:** Next.js 14 (App Router) · TypeScript · Tailwind CSS 3.4 · framer-motion · Radix Accordion · lucide-react
- **Design:** Japandi warm-minimalism — warm sand/clay/ink palette, Fraunces (display) + Inter (body), gentle motion. Light theme only.
- **Primary CTA:** "Request access" → `POST /api/waitlist` (no database; pluggable delivery).

## Local development

```bash
cd web
npm install
npm run dev        # http://localhost:3002 (admin uses 3000, API 3001)
```

## Build

```bash
npm run build && npm start
```

## Waitlist delivery

`POST /api/waitlist` validates `{ name, email, houses, message? }` (plus a hidden
honeypot) and delivers the lead via the first configured option, else logs it:

1. `WAITLIST_WEBHOOK_URL` — POSTs JSON to a Slack/Discord/Make/Zapier webhook.
2. `RESEND_API_KEY` + `WAITLIST_TO` — emails the lead via Resend.
3. **Neither set** — validates and `console.log`s the lead (dev default).

Copy `.env.example` → `.env.local` to configure. See that file for details.

## Deploy (Vercel)

New Vercel project, **Root Directory = `web/`** (same pattern as `admin/`).
Set the delivery env vars in the project settings. No backend dependency.
