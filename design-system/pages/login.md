# Page override — Login

Instagram-style auth screen (2026-06-13). Inherits MASTER except as noted.

## Anatomy (top → bottom)

1. **Brand block, centered:** 72dp rounded-square app mark (radius 20, accent tint
   12% light / 20% dark, `home_work` outlined icon 36dp in accent) + wordmark
   "Boarding House" 32/700 (`displaySmall`) + one-line tagline 14/`textSecondary`.
2. **Form (max-width 400, gutter 24):** Email and Password fields 12dp apart
   (compact IG rhythm; MASTER default for forms elsewhere stays 16). Visible
   labels kept — deliberate deviation from IG's placeholder-only fields, per
   MASTER forms rule.
3. **Error banner:** danger 12% tint container, radius 8, `error_outline` icon +
   message in danger (color + icon + text).
4. **Log in:** standard primary button (the screen's single primary action).
5. **Pinned footer (IG signature):** 0.5 hairline divider + full-width 56dp
   "Have an invite code? **Register**" (link word in accent/600). Hidden while
   the keyboard is open; disabled during login.

## Motion

One-shot entrance for the whole form: fade + 12dp upward slide, 250ms ease-out,
transform/opacity only, instant under reduced motion. Nothing else animates.
