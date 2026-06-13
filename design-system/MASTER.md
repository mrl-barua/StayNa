# Design System — MASTER (Global Source of Truth)

Generated following the `ui-ux-pro-max` skill ruleset (priority 1→10) for:
**Boarding house management mobile app (Flutter), Instagram-like flat content-first minimalism.**

Hierarchical retrieval: when building a specific screen, first check
`design-system/pages/<screen-name>.md`; if it exists its rules override this file,
otherwise this file applies exclusively. Any deviation must also be recorded in
`DESIGN.md` (UI/UX design rules §3).

## Pattern & style

- **Style:** Flat content-first minimalism (Instagram reference). No glassmorphism,
  neumorphism, or skeuomorphism anywhere. Elevation expressed by hairline dividers and
  spacing, not shadows (max elevation 1 for bottom sheets/dialogs).
- **Navigation:** Floating pill bottom bar (GNav morph, decided 2026-06-13), max 5 tabs.
  Active tab = expanded pill: accent-tinted fill (12% light / 20% dark), filled icon +
  label 14/500 in accent, h40, stadium. Inactive tabs: icon-only (outlined,
  `textSecondary`, 24dp) — recorded exception to "icon + label always"; tooltips +
  semantic labels are MANDATORY, touch targets stay ≥48dp, the pill label auto-shrinks
  (FittedBox) rather than truncating, bar text scale clamps at 1.3×. Bar: `surface` fill,
  0.5 `divider` hairline border (no shadow), stadium, margins 16 side / 12 bottom above
  safe area, height 64, floats over content (`extendBody: true`); tablet ≥1024dp:
  max-width 480, centered. Deeper screens push onto the tab's stack; back is predictable;
  no drawers/hamburgers. Creation flows are full-screen modals; contextual actions are
  bottom sheets (with drag handle + scrim 40–60%).
- **Media:** Photos (rooms, proofs) render edge-to-edge in cards with fixed aspect ratio
  (reserve space — no layout shift; `cached_network_image` with placeholder).

## Color tokens (semantic — never raw hex in widgets)

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` | `#FAFAFA` | `#000000` | Screen background |
| `surface` | `#FFFFFF` | `#121212` | Cards, sheets, bars |
| `textPrimary` | `#111111` | `#F5F5F5` | Body/headings (≥4.5:1) |
| `textSecondary` | `#737373` | `#A8A8A8` | Meta, captions (≥4.5:1 on surface) |
| `divider` | `#DBDBDB` | `#262626` | Hairline borders (visible both themes) |
| `accent` | `#0095F6` | `#0095F6` | THE one accent: primary buttons, links, active tab |
| `accentPressed` | `#1877C9` | `#3BA7F8` | Pressed state of accent |
| `success` | `#1B873F` | `#4ADE80` | Paid, accepted, resolved |
| `warning` | `#B45309` | `#FBBF24` | Partial, due soon, pending |
| `danger` | `#DC2626` | `#F87171` | Overdue, rejected (also destructive actions) |

Rules applied: `color-semantic`, `color-dark-mode` (desaturated/lighter variants, not
inversion), `color-accessible-pairs`, `color-not-only` (status always = color + icon + label).

## Typography (system font stack — SF Pro / Roboto, IG-style)

Scale: **12 / 14 / 16 / 20 / 24 / 32**. Body = 16, line-height 1.5. Weights: 400 body,
500 labels, 600–700 headings (`weight-hierarchy`). Amounts/dates in lists use **tabular
figures** (`number-tabular`). No decorative fonts; respect Dynamic Type / textScaleFactor
without truncation (`dynamic-type`, prefer wrap over ellipsis).

## Spacing, layout, shape

- 4/8 spacing scale: **4, 8, 12, 16, 24, 32, 48**. Screen gutter 16 (24+ on tablets/landscape).
- Touch targets ≥ **48×48dp**, ≥8dp between targets. List rows min height 56.
- Radius tokens: 8 (buttons, inputs), 12 (cards, sheets top corners), full (avatars, chips).
- Safe areas respected for tab bar and any bottom CTA; scrollables get bottom inset so
  content never hides behind bars (`safe-area-awareness`, `fixed-element-offset`). The
  nav bar floats over content (`extendBody`): scrollables under the shell must add the
  ambient `MediaQuery` bottom padding (helper `navBarInset`) instead of consuming it
  with a bottom `SafeArea`.
- Tablet ≥1024dp: keep bottom nav (consistency) but constrain content width and use
  two-pane lists where natural (`adaptive-navigation`, `readable text measure`).

## Iconography

One set: **Material Symbols, outlined**, 24dp, consistent stroke; filled variant only to
mark the active tab. Never emojis as icons (`no-emoji-icons`). Icon-only buttons get
tooltips/semantic labels (`aria-labels`/`voiceover-sr`).

## Component patterns

- **List row (IG feed item):** leading 40dp avatar/thumbnail (radius full or 8) → title
  16/600 + meta 14/`textSecondary` → trailing status badge or chevron. Divider hairline,
  inset 16. Press feedback: ripple/opacity within 100ms, no layout shift.
- **Status badge:** pill, 12/500 text, icon + label + tinted background (12% tint of the
  semantic color, text in the semantic color). States: Paid/Accepted (success), Partial/
  Pending/Due soon (warning), Overdue/Rejected (danger), Open (accent), Resolved (success).
- **Primary button:** filled accent, white text, height 48, radius 8, one per screen
  (`primary-action`); loading state = spinner inside button, disabled while async
  (`loading-buttons`). Destructive = danger color, confirmation dialog first.
- **Forms:** visible labels above fields (never placeholder-only), helper text below,
  validate on blur, error below field in `danger` with recovery hint, semantic keyboards
  (email/number/phone), password show/hide toggle, autofill hints, first invalid field
  focused on submit error.
- **Loading:** skeleton/shimmer for lists >300ms (no blocking spinners), reserve image
  space (CLS≈0), pull-to-refresh on all lists.
- **Empty states:** icon + one-line explanation + the action that fixes it.
- **Bottom sheets:** drag handle, swipe-down dismiss, confirm before dismissing unsaved
  input (`sheet-dismiss-confirm`).

## Motion

150–300ms micro-interactions, ease-out enter / ease-in exit, exits ~70% of enter
duration; transform/opacity only — scoped exception: the nav pill morph animates width
inside the bottom bar (expand 250ms ease-out-cubic / collapse 175ms ease-in, label fades
in the back half, instant under reduced motion); respect reduced-motion; never block
input. Page transitions: platform default (Cupertino swipe-back stays functional).

## Anti-patterns (forbidden)

Mixing styles per screen; drawers; icon-only nav (sole exception: inactive pill-nav
tabs, which keep tooltips + semantic labels); color-only status; raw hex in widgets;
ad-hoc text styles; spinners where skeletons belong; >500ms animations; touch targets
<44dp; placeholder-as-label forms; emojis as icons.
