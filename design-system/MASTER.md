# Design system — Masigla (global source of truth)

Adopted 2026-11-28, replacing the Instagram-style flat system. `DESIGN.md` records the decision;
this file is the applied ruleset for all three surfaces. Reference renders: `docs/redesign/`
(layout targets — their demo data and copy are illustrative; existing copy, data and actions win).

## Principles

- **Cards on a toned ground.** Depth is a one-step change in tone: ground → surface → sunk.
  No gradients, glows, blur, borders on cards, divider lines between rows, or shadows. The floating
  tab bar is the single shadow.
- **Three shapes only.** Pill (buttons, chips, inputs), card (radius 28; 20 for a block nested in a
  card), circle (icon buttons 48, avatars 44 or 72).
- **One accent.** The primary action, the active tab icon, the focus edge, the unread dot. One
  accent button per screen.
- **Butter means money owed.** A full butter field sits behind an amount still owed, and nowhere else
  in the app. (Admin uses it for the tile that needs action; web for one section and the footer.)
- **Sentence case everywhere.** No all-caps labels, no letter-spaced labels.
- **The word carries status.** Colour only backs it up.

## Colour tokens

| Token | Light | Dark | Dart (`context.colors.`) | Use |
|---|---|---|---|---|
| ground | `#F1F1EF` | `#0E0E10` | `background` | Screen background |
| surface | `#FFFFFF` | `#1C1C20` | `surface` | Cards, fields, controls at rest |
| sunk | `#E4E4E0` | `#34343A` | `sunk` | Segmented track, placeholders, empty pips |
| ink | `#111114` | `#26262B` | `ink` / `onInk` | Hero cards, tab bar, second buttons |
| ink-raised | `#26262B` | `#34343A` | `inkRaised` | A surface on an ink field |
| text | `#111114` | `#F4F4F5` | `textPrimary` | Text |
| muted | `#4A4A52` | `#A1A1AA` | `textSecondary` | Secondary text only |
| accent | `#0762EB` | `#4C9BFF` | `accent` / `onAccent` | The one accent (runtime-themeable) |
| butter | `#FFD84D` | `#FFD84D` | `butter` / `onButter` | Money owed; text on it is `#111114` |
| paid | `#0B5A33` on `#D5F2E0` | `#8FE3B3` on `#12351F` | `success` / `paidBg` | Status chip |
| partial | `#6B4200` on `#FFEDB3` | `#FFD98A` on `#3D2C00` | `warning` / `partialBg` | Status chip |
| overdue | `#96200F` on `#FFDCD3` | `#FFB4A5` on `#4A1A12` | `danger` / `overdueBg` | Status chip, destructive buttons |
| neutral | `#3F3F46` on `#E4E4E0` | `#D4D4D8` on `#34343A` | `neutral` / `neutralBg` | Unpaid, Full, inactive |
| info | `#0A3F9E` on `#D6E6FF` | `#A9C8FF` on `#12284F` | `info` / `infoBg` | In progress |
| destructive confirm | `#96200F` | `#96200F` | `dangerSolid` | Final confirm of a destructive action (white label) |
| scrim | `rgba(17,17,20,0.55)` | same | `scrim` | Behind sheets and dialogs |

Text on the accent is chosen by contrast (`onAccentFor`): white on `#0762EB`, ink on `#4C9BFF`.
The active tab is a white pill with dark text in both themes.

**Owner theming.** Presets are accents only — Default `#0762EB`, Japanese `#BC002D`,
Forest `#2E7D52`, Sunset `#E2603F` (dark: `#4C9BFF`, `#E2474B`, `#3FA76A`, `#F0764E`). A custom
accent overrides the preset's. Everything else is the same in every preset.

Admin and web carry the same values as CSS variables / Tailwind colours (`admin/app/globals.css`,
`web/lib/brand.ts`): `bg-background`, `bg-card`, `bg-sunk`, `bg-ink`, `bg-butter`, and
`text-paid bg-paid-bg` style pairs.

## Type

- **Display:** Bricolage Grotesque 700 — amounts, screen titles, card titles, names.
- **Text:** DM Sans 400 / 500 / 600 — everything else. (DM Sans has no ₱; a bundled one-glyph
  fallback covers it in the app, Bricolage in the CSS stack on web.)
- Every standalone money amount (a hero, a tile, a row's trailing amount, a key-value value) uses
  the display face with tabular figures (`AmountText`, `DetailRow(tabular: true)`). An amount inside
  a sentence or a row subtitle ("₱3,000 monthly · Room 2") stays in the text face, whose figures
  are proportional — DM Sans has no tabular set.

| Role | Size / line-height / tracking | Flutter `textTheme` |
|---|---|---|
| Hero amount | 72 / 0.85 / −4% | `displayLarge` |
| Display | 48 and 34 / 0.95 / −3% | `displayMedium`, `displaySmall` |
| Card headline | 28 / 1.05 / −2% | `headlineSmall` |
| Title | 22 / 1.15 / −1% | `titleLarge` |
| Row title | 16 / 600 | `titleMedium` |
| Field label | 14 / 600 | `titleSmall` |
| Body | 16 / 1.45 | `bodyLarge` |
| Secondary body | 14 / 1.45 | `bodyMedium` |
| Small | 13 / 1.4, muted | `bodySmall` |
| Button, chip labels | 16, 14, 13 / 600 | `labelLarge`, `labelMedium`, `labelSmall` |

Fonts are bundled assets in the app (`app/assets/fonts`, no runtime fetching) and loaded with
`next/font` in the two Next.js apps.

## Space

Steps 4, 8, 12, 16, 24, 32 (`Insets.xs … xxl`, `Gaps.h4 … h32`). Screen margin 16, card padding 20
(`Insets.card`), gap between cards 12, gap between groups 24. Sizes: main action 56
(`Sizes.action`), control 48, tap floor 44, chip 40, avatar 44 / 72.

## Components (Flutter: `app/lib/core/widgets/`)

| Component | Rule | Widget |
|---|---|---|
| Buttons | Filled pills. Accent for the one primary action, ink for the second, surface for the rest, overdue-tint for destructive, solid red for the final destructive confirm. | `AppButton(kind:)`; themed `FilledButton` / `OutlinedButton` / `TextButton` |
| Pinned actions | 56-tall buttons 28 above the bottom on create/edit flows, with an optional 13px note. | `BottomActions` as `bottomNavigationBar` |
| Field | Surface pill, label above at 14/600, optional leading icon, 2px accent edge on focus, helper at 13. Text areas use radius 28. | `LabeledTextField(icon:)`, `SearchField` |
| Status chip | Pill, 13/600, colours from the table. | `StatusBadge(label:, color:)` |
| List row | Title 16/600, subtitle 13 muted, optional trailing amount or chip. Starts with an avatar or with nothing — no icons in tinted squares. | `ListRow`, `AmountText`, inside an `AppCard(padding: EdgeInsets.symmetric(vertical: 8))` |
| Key-value row | Muted label, 16/600 value, no line. | `DetailRow` |
| Card | Radius 28, padding 20, surface. | `AppCard` (`nested:` for radius 20) |
| Hero card | Ink field, a 16px label, one very large amount, a 13px note. | `HeroCard` |
| Money tile | Butter field, same structure. | `HeroCard(tone: HeroTone.butter)` |
| Stat tile | Half-width surface tile. | `HeroCard(tone: HeroTone.surface, compact: true)` |
| Progress | Pill bar. | `PillProgress` |
| Segmented control | Sunk pill track, 48 tall, surface pill for the active item. | `SegmentedControl` |
| Filter chips | 40-tall pills, ink when active, surface otherwise. | `FilterPills` |
| Bottom sheet | Ground colour, radius 28 on top, drag handle, flat scrim. | theme (`showModalBottomSheet`) |
| Bill ticket | Butter top half with the amount and a progress bar, surface bottom half with three facts, two ground notches at the join. | `BillTicket` |
| Tab bar | Ink pill floating 20 above the safe area, 60 tall. Active tab: white pill, accent icon, label; the rest icon-only. A separate 60 ink circle holds the screen's add action. | `PillNavBar`; screens wrap their body in `ShellAddAction` |
| Avatar | Initials in an ink circle; butter initials for the signed-in user. | `AppAvatar(name:, self:)` |
| Header | Root tabs: title left, one circle or pill action right. Detail: back circle, title, optional action. Create/edit: close circle. | `AppTopBar(root:/close:)`, `CircleButton`, `BackCircle` |
| Section title | Display face at title size. | `SectionHeader` |
| Empty / error state | A display-size title, one sentence, at most one button. | `EmptyStateView`, `ErrorRetryView` |

## Layout — mobile app

- **Root tab screens:** title row, then content cards, then the floating tab bar.
- **Detail screens:** back circle, title, optional right action.
- **Create and edit flows** are full-screen (root navigator, no tab bar) with a close or back circle
  and the primary button pinned 28 above the bottom.
- Every scrolling screen pads its bottom with `navBarInset(context)` so the last item clears the
  tab bar; screens with a pinned button above the tab bar need more.
- A screen's "+" lives in the tab bar's action circle (`ShellAddAction`), never in a floating
  button. Screens with no add action show no circle.
- **Sign-in screens:** centred title with one line under it, fields on the plain ground with leading
  icons, a "Show" text button on password fields. First launch opens a welcome screen with
  "Log in" and "I have an invite code".
- **Swipe:** edit and delete stay as swipe actions on owner rows; no per-row trash icons. Every
  swiped action also has a visible path (tapping the row opens its edit screen, which carries the
  delete button).
- **Formats:** dates read "Nov 29, 2026" (`formatDate`), never ISO. Money is `formatPeso`; negative
  money reads "−₱680.00".
- **Accessibility:** 4.5:1 text contrast, 44px targets, a label on every icon button.
- **Strings:** every user-facing string is in both `app_en.arb` and `app_fil.arb`.

## Layout — admin console

White sidebar (logo, five nav items as pills, ink pill for the active one; theme, password and log
out at the bottom). Content on the ground colour. A 44px display title per page. Number tiles in one
wrapping row, butter for the tile that needs action. Tables inside a radius-28 surface card; tables
may keep 1px row lines. Dialogs are radius-28 surface cards, 480 wide. At phone width the sidebar
stacks above the content and tables scroll sideways inside their card.

## Layout — marketing site

Plain header (logo, three links, one ink pill button). Headlines in the display face, never more
than two lines at any width. One accent button per section. Real app fragments built from the
components above in place of phone mockups. A full-width butter section and a full-width ink section
for the request-access form. Three pricing cards with Pro on ink. A butter footer with the wordmark
set very large. Light theme only.

## Logo

A door in a room.

```svg
<svg viewBox="0 0 120 120"><rect width="120" height="120" rx="34" fill="#111114"/>
<path d="M37 98V58a23 23 0 0 1 46 0v40z" fill="#FFD84D"/>
<circle cx="71" cy="74" r="5.5" fill="#111114"/></svg>
```

Wordmark: "StayNa" in Bricolage Grotesque 700 at −4% tracking.
