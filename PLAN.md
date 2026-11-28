# Masigla migration plan

Status: **awaiting approval. Nothing has been changed yet.** Visual and layout only: no changes to
business logic, route paths, API contracts, data models or permissions.

## 1. What exists today

| Surface | Where the theme lives | Notes |
|---|---|---|
| Flutter app | `app/lib/core/theme/` — `app_colors.dart` (10 tokens, `ThemeExtension`), `app_palettes.dart` (4 presets × light/dark, 12 accent swatches), `app_spacing.dart` (`Insets`, `Gaps`, `AppRadius` 8/12, `IconSizes`), `app_theme.dart` (`ThemeData`, 12–32 type scale, no font family so it renders Roboto) | Screens are clean: zero raw hex in `features/`. 56 screen files, 13 shared widgets in `core/widgets/` (1,665 lines). Runtime accent is resolved in `features/branding/application/branding_providers.dart`. |
| Admin | `admin/app/globals.css` (shadcn HSL variables, light + `.dark`), `admin/tailwind.config.ts`, Inter via `next/font`, 10 shadcn primitives in `components/ui/` | Dark theme via `next-themes`. |
| Web | `web/lib/brand.ts` (single colour source) → `web/tailwind.config.ts` (sand/ink/clay names), `web/app/globals.css`, Fraunces + Inter via `next/font` | No dark theme. Has shadows, a paper-grain overlay, `PhoneFrame` mockups. `web/assets/fonts/` feeds `opengraph-image.tsx`. |

Other facts that shape the plan:

- `docs/redesign/` has 97 reference renders plus `INDEX.md`. They are rendered with a fallback
  heading font, so letterforms will differ from the real Bricolage Grotesque.
- `design-system/MASTER.md` and `design-system/pages/*.md` describe the old system and need
  rewriting alongside `DESIGN.md`.
- Create and edit forms are routes **inside** the shell branches, so the tab bar shows on them today.
- Five screens use `FloatingActionButton.extended` (recurring charges, expenses, house rules,
  catalog, tenant visitor passes). 14 files use `navBarInset`.
- The only test that pins the old look is `app/test/pill_nav_bar_test.dart`. It will be updated, not deleted.

## 2. Blocking questions

1. **Screenshot capture process: there is none in the repo.** `docs/views/README.md` says the app
   shots came from a Flutter web build in a headless browser, but no script, Playwright dependency
   or seed-and-capture tooling is tracked. Either point me at the script, or approve adding one
   (`scripts/capture-views/`, Playwright, driving `flutter build web` + the two Next apps against the
   seeded local DB). Without it I cannot do the per-phase "regenerate and look" step.
2. **The "+" circle on screens with no add action** (owner Dashboard, Payments, Profile; tenant Home,
   Bills, Alerts, Profile). The renders show it everywhere. Recommended: hide the circle there and
   let the bar sit alone. Alternative: owner "+" always opens the existing add sheet (room / house);
   tenant "+" always opens New ticket.
3. **Content the renders drop.** `Dashboard.png` has no revenue chart, occupancy ring, report links
   or plan card; `TenantHome.png` has no room items or vacant-rooms list. Recommended: keep
   everything listed in `_screen-text.json`, restyled as cards below the rendered content. Dropping
   the report links would make three screens unreachable. The same rule for admin and web:
   `INDEX.md` calls the renders' data and text illustrative, so existing copy, data and actions win.
4. **Strings composed by the backend.** The ISO date in "requested a pass for … on 2026-11-29"
   (`visitor-passes.service.ts:80`) and "room Room 1." (`auth.service.ts:165`) are stored
   notification text. The backend is not one of the three surfaces. Recommended: fix the two
   template strings in the backend (two lines, new notifications only; old rows keep old text).
   Alternative: leave the backend alone and accept those two.
5. **Web dark theme.** Phase 1 says light and dark for all three surfaces; the marketing site has no
   dark mode. Recommended: light only on web.
6. **Delete without swipe.** Removing per-row trash icons (expenses, house rules) leaves swipe as the
   only delete path, which breaks `DESIGN.md`'s "swipes are shortcuts only" rule and is not
   reachable by screen reader. Recommended: tapping the row opens its edit screen, which carries an
   overdue-tint "Delete" button.
7. **`CLAUDE.md` has your uncommitted edits**, and phase 8 needs to change its UI rule. Recommended:
   you commit your edits first; otherwise I change only that one line and leave the rest unstaged.

## 3. Proposals to confirm

### Owner theming

`OwnerAppearance.png` shows each preset as a single colour dot, so:

- **A preset is an accent.** Default `#0762EB`, Japanese `#BC002D`, Forest `#2E7D52`,
  Sunset `#E2603F` (the existing preset accents). Dark theme: `#4C9BFF`, `#E2474B`, `#3FA76A`,
  `#F0764E` (the existing dark preset accents), each put through the same contrast check. Ground, surface, sunk, ink, butter and all status
  colours are fixed across presets. The custom accent still overrides the preset's.
- `accent` stays the runtime variable; `BrandPreset` API values and `Brand` JSON are untouched.
- Swatch list: `#0095F6` is replaced by `#0762EB` as the first swatch. Owners who saved `#0095F6`
  keep it.
- Text on accent is chosen by contrast (white or ink), not hardcoded white. This is required
  anyway: white on the dark accent `#4C9BFF` is about 2.8:1, so dark theme uses ink text on accent.
- Alternative if you want presets to feel more distinct: tint ground and sunk per preset. More
  tokens, more contrast checking; not recommended.

### Mockup-only features

| Feature | Finding | Plan |
|---|---|---|
| "Move out" on tenancy detail | Exists: `archiveTenancy` + confirm dialog in `room_detail_screen.dart` | Implement: reuse that flow from tenancy detail |
| Share receipt on bill detail | Exists in `bill_detail_screen.dart` | Restyle only |
| Statement link in tenant profile | Route exists; tenancy id is available from `myRoomProvider`; the screen is Pro-gated server-side, the PDF is not | Implement: same two entries the Bills screen already shows, same gating |
| "Left to pay" on tenant home and bills | No totals endpoint and no balance on `tenancies/me`; `GET /bills/me` is cursor-paginated, so a client sum can be wrong | **Not built.** Needs a backend total. Tenant home and bills render without the butter tile until then |
| "% collected" on owner dashboard | Dashboard returns collected this month and all-time outstanding, no "billed this month" | **Not built.** The hero shows the collected amount and the review strip, without the progress bar and "% of billed" line |

## 4. Conflicts between the prompt and the code

- **`DESIGN.md` timing.** `CLAUDE.md` says deviations are recorded in `DESIGN.md` first; the prompt
  puts the update in phase 8. Plan: a short dated decision entry in phase 1, full rewrite in phase 8.
  `CLAUDE.md`'s "Instagram-style flat design" line is also updated in phase 8.
- **Tab bar on create/edit flows.** Fixed by giving those routes `parentNavigatorKey` (root
  navigator). Paths do not change. This touches `app_router.dart`, so it is called out here.
- **Tab bar spec vs. the existing morph.** `DESIGN.md` specifies an accent-tinted pill with a
  hairline border and no shadow; the new bar is ink with a white active pill and a shadow. The
  tooltip, semantics, badge and reduced-motion behaviour are kept.
- **"No divider lines between list rows" vs. admin tables.** The prompt allows 1px row lines in
  admin tables only; the app loses all dividers.
- **Raw values.** "boarding_house 1.0.0 (1)" comes from `profile_screen.dart:163` (fix: show
  "StayNa 1.0.0 (1)"). "Rent 2026-11" is not produced by any code I can find: the cron and the
  transfer flow write "Rent for November 2026", so it looks like hand-entered demo data and gets no
  code fix. "₱-680.00" comes from `formatMoneyString` in `statements/domain/models.dart`; the fix
  goes into the app formatters and `admin/lib/utils.ts` so "−₱680.00" is used on both.
- **All-caps section labels** are applied in widgets (`async_states.dart:161`,
  `dashboard/presentation/widgets/kpi_card.dart:42`), not in the ARB strings. Removed in phase 2;
  any ARB string that is itself capitalised wrongly is fixed in the phase that owns its screen.
- **Welcome screen.** It needs a new `/welcome` route and a first-launch redirect. This is the one
  route addition, sanctioned by the prompt; no existing path changes.
- **Admin at phone width.** The console has a navigation drawer today; the prompt replaces it with
  a sidebar stacked above the content.
- **Tabular figures.** If either bundled font lacks `tnum`, I stop and tell you rather than swap
  the face.
- **`ui-ux-pro-max`.** Consulted before each Flutter UI phase as `CLAUDE.md` requires. `DESIGN.md`
  notes its search scripts are broken on this machine, so its `SKILL.md` ruleset is applied directly.
  The server-rendered PDF is backend and stays as is unless question 4 is answered "fix backend".
- **Fonts.** Both are OFL on Google Fonts and need downloading into `app/assets/fonts/`. I will
  check each file carries the `tnum` feature before relying on tabular figures.
- **Emulators are banned on this machine.** App verification uses the web build for screenshots and
  the USB device for a final pass per phase where one is attached.

## 5. Phases

One commit per phase, on a new branch `feat/masigla` (currently on `main`). The modified `CLAUDE.md`
and the untracked `docs/redesign/`, `docs/views/` stay out of phase commits until you say otherwise (see question 7).
After each phase: analyzer or linter, tests, regenerate that surface's screenshots, fix, short note.

| # | Commit | Files |
|---|---|---|
| 1 | `feat(theme): masigla tokens and fonts` | **App:** `core/theme/app_colors.dart` (add sunk, ink, inkRaised, onAccent, butter, and fg/bg pairs for paid, partial, overdue, neutral, info; keep existing names so screens compile), `app_palettes.dart`, `app_spacing.dart` (radius 28/20, sizes 56/48/44/40, nav inset), `app_theme.dart` (families, new scale, pill buttons and inputs, no borders or elevation), `pubspec.yaml`, `assets/fonts/*`. **Admin:** `globals.css`, `tailwind.config.ts`, `app/layout.tsx`. **Web:** `lib/brand.ts`, `tailwind.config.ts`, `globals.css`, `app/layout.tsx`, `assets/fonts/*`. **Docs:** decision entry in `DESIGN.md`. Screens shift colour and font here; no layout edits. |
| 2 | `feat(app): masigla shared widgets` | `core/widgets/`: rework `pill_nav_bar.dart` (ink bar + action circle), `status_badge.dart`, `labeled_text_field.dart`, `search_field.dart`, `section_widgets.dart`, `async_states.dart` (empty state), `skeleton.dart`, `error_banner.dart`, `swipe_actions.dart`. New: avatar, hero card, money tile, bill ticket, list row, segmented control, filter chips, circle button, pinned-button scaffold. `core/router/role_shell.dart` (screens register their add action; the shell shows the active one). `core/utils/formats.dart` (negative money, short date). `test/pill_nav_bar_test.dart` + tests for the formatters. |
| 3 | `feat(app): masigla sign-in and welcome` | `features/auth/presentation/{login,register,forgot_password,verify_email,splash}_screen.dart`, new `welcome_screen.dart` + `/welcome` route and first-launch flag, `unknown_route_screen.dart`, the auth error screen, `app_en.arb`, `app_fil.arb`. |
| 4 | `feat(app): masigla owner shell` | By tab: dashboard, reports ×3, subscription ×2, owner bills · rooms, house and room detail and forms, tenancy detail, tenant form, identity, guest, transfer, add charge, catalog, orders, rules, templates, expenses · payments, payment review · owner tickets, ticket detail, owner visitor passes · profile, edit, change and delete account, appearance, notifications, FAQ, statement, tour. `app_router.dart` (root-navigator flags). Removes the five FABs and the trash icons. |
| 5 | `feat(app): masigla tenant shell` | my room, catalog, orders, house rules, visitor passes ×2 · bills, bill detail, submit payment · tickets ×3 · alerts · profile (statement link). `app_router.dart` (root-navigator flags for the tenant create flows). |
| 6 | `feat(admin): masigla console` | `components/ui/*` (10 primitives), `app-shell`, `app-logo`, `stat-cards`, the 5 page views, 8 dialogs, `login-form`. |
| 7 | `feat(web): masigla marketing site` | `components/sections/*` (11), `components/ui/*`, `components/mockups/*` rebuilt as app fragments (`PhoneFrame` and paper grain removed), `download`, `privacy`, `terms`, `not-found` (styling only), `opengraph-image.tsx`. |
| 8 | `feat(brand): masigla logo, icon and splash` | `app/assets/logo/*`, launcher-icon and native-splash config and regenerated Android/iOS assets, `core/widgets/app_logo.dart`, admin and web logo + `icon.png`, `apple-icon.png`, `manifest.ts`. Rewrite `DESIGN.md` §UI/UX, `design-system/MASTER.md` and `pages/*`, the `CLAUDE.md` UI rule, `docs/views/README.md` §2. |

Fix-while-there items land in the phase that owns the file: date and money formats in 2, avatars in
2, payment-review empty proof state in 4, back buttons on `/notifications`, `/statement/:id`,
`/appearance`, `/faq` and `/profile/*` in 4 (a back circle that falls back to the role home when
there is nothing to pop).

## 6. Not doing

- Backend totals for "left to pay" and "% collected" (new API fields).
- A web dark theme, unless question 5 says otherwise.
- Filipino screenshots; the Filipino strings are added and analyzed, not captured.
- Riverpod, Flutter or Next upgrades.
