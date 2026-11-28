# capture-views

Regenerates the screenshots in `docs/views/` from the local demo data. Uses the Chrome already
installed on the machine (`playwright-core`, no browser download) — never an Android emulator.

```bash
npm install            # once, in this folder
node capture.mjs app   # 412 × 915 @2x, from a Flutter web build
node capture.mjs web   # 1440 and 390 wide, full page
node capture.mjs admin # 1440 (plus one dark and one 390 shot)
```

Options: `--only <regex>` captures matching files only (one run logs in once per role, so pass several screens as one pattern: the login endpoint is rate-limited); `--out <dir>` writes somewhere other
than `docs/views` (useful for a quick look without touching the committed set).

## Prerequisites

| Surface | Needs |
|---|---|
| all | `docker compose up -d db`, the demo data, and the API on :3001 (`cd backend && npm run start`) |
| app | A web build: `cd app && flutter create --platforms=web . && flutter build web --dart-define=API_BASE_URL=http://127.0.0.1:3001`. The script serves `app/build/web` on **:3003**, which is the origin `CORS_ORIGINS` allows in `backend/.env`. `app/web/` is git-ignored; discard the `.metadata` change `flutter create` makes. |
| web | `cd web && npm run dev` (:3002) |
| admin | `cd admin && npm run dev` (:3000) and `ADMIN_PASSWORD=…` (plus `ADMIN_EMAIL` if not `admin@example.com`) |

Logins default to the seed owner (`owner@example.com`) and the demo tenant (`tenant@example.com`);
override with `OWNER_PASSWORD` / `TENANT_PASSWORD`.

## What it covers

- **app:** every entry in `docs/views/app/_screen-text.json` that is reachable by route. Routes
  there contain record ids from the demo database, so that file must match the local data.
  Onboarding tours are suppressed except on the two `…-onboarding-tour` shots.
- **Not automated:** shots that need interaction — menus and sheets (`10b`, `13b`, `25b`), the
  login error states, and the admin dialogs and row menus.
