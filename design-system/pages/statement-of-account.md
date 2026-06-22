# Page override — Statement of Account (owner + tenant)

Instagram-style content-first ledger (shipped Phase 2; doc added 2026-06-22).
Inherits MASTER except as noted. The feature spec — ledger math, Pro-gating, and
the server-side PDF — lives in `PHASE2.md` §1; this page documents the screen only.

A formal, bank-statement-style ledger for a single tenancy over a date range:
opening balance → dated charges/payments with a running balance → closing balance,
plus informational memos, exportable as a PDF. Reached by the **owner** (Pro-gated
upstream) and the **tenant** (gated on their owner's tier; a `403` is surfaced
gracefully here, not as a crash).

## Anatomy (top → bottom)

1. **App bar:** title "Statement of Account" + a single **Export PDF** action
   (`ios_share` outlined, tooltip "Export PDF"). While exporting it swaps to an
   18dp inline spinner; tapping it generates the PDF server-side and opens the
   OS share sheet. Hidden until the statement has loaded.
2. **Header card** (standard card, padding 16): house name `titleMedium` + address
   `bodySmall`/`textSecondary`; then flat key-value rows — **Tenant**, **Room**,
   **Owner** (64dp `textSecondary` label left, value right).
3. **Period card:** `date_range` leading icon → "from – to" `titleSmall` title →
   "Generated <date>" `bodySmall`/`textSecondary` subtitle → **Change** text button
   (trailing) opening a date-range picker. Defaults to move-in → today.
4. **Ledger** (section header "Ledger", standard card):
   - **Opening balance** row — emphasized (`titleSmall`), balance only, no date.
   - **Entries** in date order: description `bodyMedium` + date `bodySmall`/
     `textSecondary`; trailing amount — a charge as `+₱` (neutral), a payment as
     `−₱` (`success`); running **balance** under it (`textSecondary`). Tabular
     figures throughout (money never reflows). Sign + color carry the debit/credit
     signal, never color alone.
   - Empty range → "No charges or payments in this period." `bodyMedium`/
     `textSecondary`.
   - Hairline divider → **Total Charges**, **Total Payments** (`success`),
     then **Closing balance** — emphasized (`titleSmall`).
5. **Memos** (section header "Memos", standard card): **Deposit held**,
   **Advance held**, **Pending review** ("None", or "N · ₱X" of in-flight
   submissions) on hairline-divided rows, closed by a `bodySmall`/`textSecondary`
   footnote: memos are informational and not part of the running balance; payments
   still in review are excluded until accepted.

## States

Skeleton list while loading · pull-to-refresh on the ledger · `ErrorRetryView` on
failure, which is also where a non-Pro `403` lands (a recoverable error with retry,
not a dead end). The exported PDF is rendered server-side (`pdfmake`) so the in-app
ledger and the document are the single source of truth on the money math.
