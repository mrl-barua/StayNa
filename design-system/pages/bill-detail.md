# Page override — Bill detail (tenant)

Instagram-style content-first redesign (2026-06-13). Inherits MASTER except as noted.

## Anatomy (top → bottom)

1. **Hero summary card** (standard card, padding 16):
   - Identity row: 44dp accent-tinted leading icon by bill type (radius 8) —
     `home` = rent / `group` = guest fee / `receipt` = other charge → description
     20/600 + type caption ("Rent bill" / "Guest fee" / "One-time bill") →
     bill status badge.
   - **Guest-fee bills** (`GUEST`, added 2026-06-13 with per-guest billing): the
     recurring per-guest charge. They carry the `group` icon and the "Guest fee"
     caption; the description enumerates the guests covered. The Details "Type"
     row reads "Guest fee". Otherwise identical to rent/other — same amount,
     progress bar, payment history, and submit flow.
   - Headline amount 32/700 **tabular figures**: remaining (if partially paid),
     total due (if untouched), or full amount with "Paid in full" (settled).
   - Due line: `event` icon + "Due in N days / Due today / N days overdue · date",
     colored by urgency (danger overdue, warning ≤3 days, textSecondary else).
     Hidden when settled.
   - **Segmented progress bar** h8, stadium: paid (success) → pending review
     (warning) → remaining (divider). Static — no width animation. Legend rows
     below: 10dp color dot + label + tabular amount (dot color never the only
     signal; every row is labeled).
2. **Details section:** flat key-value rows (label `textSecondary` left, value
   14/500 right, hairline divider inset 16): type, billed amount, due date,
   payments submitted.
3. **Payment history:** section header shows count. Rows: 44dp proof thumbnail →
   amount 16/600 tabular → "Submitted 2d ago · Reviewed <date>" meta → payment
   status badge. Rejected payments get a danger-tinted reason banner (icon +
   text) under the row, aligned to the 72 inset. Empty state: mini icon +
   title + explanation block.
4. **Pinned CTA** (unsettled only): surface bar with 0.5 hairline top border +
   "Submit payment" primary button (matches login footer treatment).

## Badges

Bill/payment status badges include icons app-wide (check/timelapse/schedule/
error/cancel) — color + icon + label, per MASTER `color-not-only`.
