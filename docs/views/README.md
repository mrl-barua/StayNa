# StayNa — every view, and how the product works

This folder is a visual snapshot of StayNa for review. It holds 113 screenshots of the three user-facing surfaces plus this guide. Paste this file (and the images you care about) into an AI or hand it to a designer and ask for improvements.

- `app/` — the Flutter mobile app (owner and tenant), 77 screenshots
- `admin/` — the super-admin web console, 26 screenshots
- `web/` — the public marketing site, 10 screenshots
- `app/_screen-text.json` — the visible text of every app screen, keyed by screenshot file, with its route

## 1. What StayNa is

StayNa is a boarding-house management product for the Philippines (currency ₱, timezone Asia/Manila, English and Filipino UI). A boarding house rents rooms or bed spaces to tenants who pay monthly.

There are three kinds of user:

| Role | Uses | What they do |
|---|---|---|
| **Admin** (the StayNa operator) | Admin web console | Creates owner accounts, sets their subscription tier, handles upgrade requests and access requests, supports owners |
| **Owner** (landlord) | Mobile app, owner shell | Manages houses, rooms, tenants, bills, payment reviews, tickets, expenses, reports |
| **Tenant** (boarder) | Mobile app, tenant shell | Sees their room, pays bills by uploading proof, files tickets, requests visitor passes, orders items |

It is invite-only at every level. Owners cannot sign up themselves: they request access on the marketing site and an admin creates the account and hands over a one-time password. Tenants cannot sign up themselves either: the owner creates the tenancy, the app generates an invite code, and the tenant registers with that code.

### Subscription tiers

| Tier | Houses | Rooms per house | Notes |
|---|---|---|---|
| Free | 1 | 5 | |
| Standard | 5 | unlimited | ₱99 / month |
| Pro | unlimited | unlimited | adds reports, expenses, theming |

Tier payment is offline. An owner sends an upgrade or downgrade request from the app; the admin collects payment outside the system and sets the tier and paid-through date in the console. An owner who ends up over their cap gets houses or rooms locked, never deleted.

### The core money loop

1. The owner adds a tenant to a room with a monthly rent and a due day.
2. A scheduled job creates the rent bill each month. The owner can add one-off charges (electricity, water, penalties) or recurring charge templates.
3. The tenant opens the bill, pays outside the app (GCash, cash, bank), and submits the amount with a photo of the receipt. Partial payments are allowed.
4. The owner reviews each submission and accepts or rejects it. A rejection needs a reason, which the tenant sees.
5. Bill status is derived from accepted payments: Unpaid → Partial → Paid, or Overdue once past the due date.
6. Both sides get in-app notifications (due soon, overdue, payment decided, new proof submitted).

Nothing involving money is ever hard-deleted: bills are voided, tenancies and houses are archived, owner accounts are suspended.

## 2. Design rules the app follows

These come from `DESIGN.md` and `design-system/MASTER.md` in the repository (the "Masigla" system,
adopted 2026-11-28). Suggestions that break them need a deliberate decision.

- Cards on a toned ground: white radius-28 cards on a warm grey background. Depth is tone only: no
  borders, dividers, gradients, blur or shadows (the floating tab bar is the one exception).
- Three shapes: pills (buttons, chips, inputs), cards, circles.
- One accent colour (blue `#0762EB`) for the primary action. Butter `#FFD84D` only behind money
  still owed. Other colours are status chips (paid, partial, overdue, neutral, in progress).
- Bricolage Grotesque for amounts, titles and names; DM Sans for everything else. Sentence case.
- Bottom tab navigation is the only root structure: five tabs per role in a floating ink pill; the
  active tab is a white pill with its label, the rest are icon-only. A separate circle beside the
  bar holds the current screen's add action.
- Create and edit flows are full-screen with the primary button pinned at the bottom.
- Owner list rows support swipe: right reveals Edit, left reveals the destructive action, which
  always asks for confirmation. Every swiped action is also reachable by tapping the row.
- Light and dark themes. Pro owners can pick a theme preset (an accent) or a custom accent that
  also applies to their tenants.

The screenshots are regenerated with `scripts/capture-views` (see its README). `docs/views-before/`
holds the set from before the redesign.

As of 2026-11-28 all three folders show the new design. Shots that need interaction are not
automated and were removed here (they remain, in the old design, in `docs/views-before/`): the
app's menus, sheets and error states (`04-login-error`, `05-auth-error-screen`, `10b`, `13b`, `25b`)
and the admin's dialogs, row menus, search states and owner detail.

## 3. Mobile app (`app/`)

Captured at 412 × 915 (2× pixel density) from a web build of the same Flutter code, so layout and styling match the phone app. See section 6 for what that means in practice.

### 3.1 Signed-out screens (`app/00-auth/`)

| File | Route | What it shows |
|---|---|---|
| `01-login.png` | `/login` | Logo, tagline, email and password, forgot-password link, link to register with an invite code |
| `02-register.png` | `/register` | Tenant registration: invite code, full name, email, optional phone, password |
| `03-forgot-password.png` | `/forgot-password` | Enter email to receive a 6-digit reset code |
| `04-login-error.png` | `/login` | Inline "Incorrect email or password" error above the Log in button |
| `05-auth-error-screen.png` | — | Full-screen error with "Try again" and "Log out", reached by navigating away right after a failed login. Looks like an unintended state — worth reviewing |
| `06-unknown-route.png` | any bad link | "Page not found" with a Go home button |

### 3.2 Tenant shell (`app/tenant/`)

Tabs: **Home · Bills · Tickets · Alerts · Profile**

| File | Route | What it shows |
|---|---|---|
| `01-home-my-room.png` | `/t/home` | "My Room": room name, house and address, monthly rent, due day, move-in date, room sharing (slots occupied), items in the room, links to house rules, visitor passes, ordering, and a list of other vacant rooms with prices |
| `02-order-catalog.png` | `/t/home/order` | Catalog of items the house sells (water, meals, laundry) with Add buttons |
| `03-my-orders.png` | `/t/home/orders` | Order history — empty state here |
| `04-house-rules.png` | `/t/home/house-rules` | Numbered house rules with an Acknowledge button |
| `05-visitor-passes.png` | `/t/home/visitor-passes` | The tenant's visitor pass requests with status and Cancel |
| `06-visitor-pass-new.png` | `/t/home/visitor-passes/new` | Request form: visitor name, visit date, duration in days, note |
| `07-bills.png` | `/t/bills` | Outstanding bills with status badges (Unpaid, Partial, Overdue), plus statement of account and PDF download |
| `08-bill-detail.png` | `/t/bills/bill/:id` | Amount remaining, due date, paid vs remaining, details, payment history, Submit payment button |
| `09-submit-payment.png` | `/t/bills/bill/:id/pay` | Amount paid and proof-of-payment photo |
| `10-tickets.png` | `/t/tickets` | Tenant's tickets with category, age and status |
| `11-ticket-new.png` | `/t/tickets/new` | Category, title, description, up to 3 photos |
| `12-ticket-detail.png` | `/t/tickets/ticket/:id` | Status stepper (Open → In progress → Resolved), description, comment thread with the owner |
| `13-alerts.png` | `/t/alerts` | Notification list with Mark all read |
| `14-profile.png` | `/t/profile` | Name, email, phone, links to appearance, change password, support, terms, privacy, about, replay app tour |
| `15-profile-edit.png` | `/profile/edit` | Name and phone |
| `16-change-password.png` | `/profile/change-password` | Current, new and confirm password |
| `17-appearance.png` | `/appearance` | Language (system, English, Filipino), brightness (light, system, dark); theme is set by the landlord |
| `18-statement-of-account.png` | `/statement/:tenancyId` | Dated ledger of charges and payments with running balance, Export PDF |
| `19-faq.png` | `/faq` | Tenant FAQ accordion |
| `20-bills-onboarding-tour.png` | `/t/bills` | First-visit coach-mark tour overlay (Skip / Next) |
| `21-home-dark.png`, `22-bills-dark.png` | | Dark theme samples |

### 3.3 Owner shell (`app/owner/`)

Tabs: **Dashboard · Rooms · Payments · Tickets · Profile**

| File | Route | What it shows |
|---|---|---|
| `01-dashboard.png` | `/o/dashboard` | This month collected and outstanding, 6-month revenue chart, occupancy ring, active tenants, report shortcuts, "needs attention" list (payments to review, overdue) |
| `02-dashboard-arrears.png` | `/o/dashboard/arrears` | Arrears aging in 0–30, 31–60, 61–90, 90+ day buckets per house, with Export |
| `03-dashboard-revenue.png` | `/o/dashboard/revenue` | Revenue report: house filter, total revenue, average occupancy, 12-month chart and monthly breakdown |
| `04-dashboard-pnl.png` | `/o/dashboard/pnl` | Profit and loss: revenue, expenses, net, monthly breakdown |
| `05-subscription-upgrade.png` | `/o/dashboard/upgrade` | Request upgrade — shown here in its "already on Pro" state |
| `06-subscription-downgrade.png` | `/o/dashboard/downgrade` | Pick a lower tier with an optional note; an admin handles it |
| `07-bills.png` | `/o/bills` | All bills across houses with tenant, room, due date and status |
| `09-bill-detail.png` | `/o/bills/bill/:id` | Bill detail with Void bill, payment history, share receipt |
| `10-rooms.png` | `/o/rooms` | Houses with their rooms, rent and occupancy ("1 free", "Full") |
| `10b-rooms-add-menu.png` | `/o/rooms` | Add sheet: add room to a house, or add a boarding house |
| `11-new-house.png` | `/o/rooms/new-house` | Name and address |
| `12-new-room.png` | `/o/rooms/new-room` | Room name, capacity (beds), monthly rate, notes |
| `13-house-detail.png` | `/o/rooms/house/:id` | House details, then links: house rules, recurring charges, expenses, ordering toggle, catalog, orders |
| `13b-house-menu.png` | same | Overflow menu: Archive house |
| `14-house-edit.png` | `…/edit` | Edit name and address |
| `15-catalog.png` | `…/catalog` | Items tenants can order, with Archive and Add item |
| `16-catalog-new-item.png` | `…/catalog/new` | Name, price, category, stock count, promo price and promo window |
| `18-house-orders.png` | `…/orders` | Tenant orders for the house — empty state here |
| `19-house-rules.png` | `…/rules` | Rules list with Delete and Add rule |
| `20-bill-templates.png` | `…/bill-templates` | Recurring charges — empty state here |
| `21-bill-template-new.png` | `…/bill-templates/new` | Name, amount, due day, scope |
| `22-expenses.png` | `…/expenses` | Expense list with Delete and Add expense |
| `23-expense-new.png` | `…/expenses/new` | Amount, category, date incurred, note |
| `25-room-detail.png` | `/o/rooms/room/:id` | Room rate, capacity, tenants in the room, room items |
| `25b-room-menu.png` | same | Overflow menu for the room |
| `26-room-edit.png` | `…/edit` | Edit name, capacity, rate, notes |
| `27-add-tenant.png` | `…/add-tenant` | Tenant name, rent, due day, move-in date, grace period, accepted payment methods, late-payment rules |
| `28-tenancy-detail.png` | `…/tenancy/:id` | Tenant summary, contact, rent, payment terms, address and ID, guests, bills, Add charge, View statement |
| `30-tenant-identity.png` | `…/identity` | Private record: permanent address, ID type, ID number |
| `31-add-guest.png` | `…/add-guest` | Guest name and optional monthly fee |
| `32-add-charge.png` | `…/add-charge` | One-off charge: description, amount, due date |
| `33-transfer-room.png` | `…/transfer` | Move the tenant to another room; lists rooms with rate and occupancy |
| `34-statement-of-account.png` | `/statement/:tenancyId` | Ledger for a tenant with Export PDF |
| `35-payments.png` | `/o/payments` | Pending and History tabs of payment submissions |
| `36-payment-review.png` | `/o/payments/review/:id` | Amount, tenant, room, bill, dates, proof photo, Reject… and Accept |
| `37-tickets.png` | `/o/tickets` | Active and Resolved tabs, link to visitor passes |
| `38-ticket-detail.png` | `/o/tickets/ticket/:id` | Status control, tenant and room, description, comments |
| `39-visitor-passes.png` | `/o/tickets/visitor-passes` | Pending and Decided tabs with Deny… and Approve |
| `40-profile.png` | `/o/profile` | Same structure as the tenant profile, plus subscription and owner settings |
| `41-profile-edit.png`, `42-change-password.png` | | Shared with the tenant shell |
| `43-delete-account.png` | `/profile/delete-account` | Explains what deletion removes and what is retained |
| `44-appearance.png` | `/appearance` | Language, brightness, theme presets (Default, Japanese, Forest, Sunset) and accent colour; applies to the owner's tenants too |
| `45-notifications.png` | `/notifications` | Owner notifications |
| `46-faq.png` | `/faq` | Owner FAQ accordion |
| `47-rooms-onboarding-tour.png` | `/o/rooms` | First-visit coach-mark tour overlay |
| `48`–`50` `…-dark.png` | | Dark theme samples: dashboard, rooms, payments |

## 4. Admin console (`admin/`)

A Next.js web app captured at 1440 × 900. The left sidebar has five sections: **Owners · Access requests · Invite codes · Audit log · Admins**, with theme toggle, change password and log out at the bottom.

| File | Page | What it shows |
|---|---|---|
| `01-login.png`, `02-login-error.png` | `/login` | Sign-in form and its error state |
| `03-owners-dashboard.png` | `/owners` | KPI cards (total owners, overdue, plan changes, houses, rooms, tenancies, unpaid bills), plan-change requests panel, searchable and sortable owners table |
| `04-owners-search.png`, `05-owners-empty-state.png` | `/owners` | Search results and the no-match empty state |
| `06-owner-actions-menu.png` | `/owners` | Row menu: Edit details, Manage subscription, Reset password, Suspend |
| `07-edit-owner-dialog.png` | | Edit name, email, phone |
| `08-manage-subscription-dialog.png` | | Set tier and paid-through date |
| `09-reset-password-confirm.png`, `10-suspend-owner-confirm.png` | | Confirmation dialogs |
| `11-create-owner-dialog.png` | | Create owner: name, email, phone |
| `12-one-time-credential-dialog.png` | | Temporary password shown once, with copy button |
| `13-owners-filter-menu.png` | `/owners` | Filter by status and plan |
| `14-owner-detail.png` | `/owners/:id` | Read-only drill-down: payment totals, locks and caps, houses, rooms, tenants, orders |
| `15-tenancy-statement-dialog.png` | | Statement of account for one tenant |
| `16-access-requests.png` | `/waitlist` | Leads from the marketing site's request-access form |
| `17-invite-lookup-empty.png`, `18-invite-lookup-result.png` | `/invites` | Look up a tenant invite code and void it |
| `19-audit-log.png` | `/audit-logs` | Every mutating admin and money-path action |
| `20-admins.png`, `21-create-admin-dialog.png` | `/admins` | Admin accounts and the create dialog |
| `22-change-password-dialog.png` | | Change own password |
| `23-owners-dashboard-dark.png`, `24-owner-detail-dark.png` | | Dark theme |
| `25-owners-dashboard-mobile.png`, `26-mobile-nav-drawer.png` | | 390 px wide layout and its navigation drawer |

## 5. Marketing site (`web/`)

A Next.js site. Its only job is to explain the product and collect access requests.

| File | Page | What it shows |
|---|---|---|
| `01-home-desktop.png`, `01-home-mobile.png` | `/` | Full page: hero ("Bahay, organisado."), trust strip, problem, features, how it works, owners vs tenants, pricing, FAQ, request-access form |
| `01-home-hero-viewport.png` | `/` | Above-the-fold view only |
| `02-download-*.png` | `/download` | App download page |
| `03-privacy-*.png`, `04-terms-*.png` | `/privacy`, `/terms` | Legal pages |
| `05-waitlist-form-validation.png` | `/` | Request-access form after submitting empty |

## 6. How these were captured, and what is missing

- All data is local demo data: one owner on the Pro tier with one house, five rooms, four tenants, a handful of bills, two tickets, three expenses, three catalog items and one visitor pass. Dates are relative to 26 Nov 2026.
- The mobile app was captured from a web build of the Flutter code in a headless browser at phone size, not from a physical phone. Layout, colours and text are the same code; fonts (Roboto), the status bar, safe-area insets and native pickers differ from a real Android device.
- App screenshots are one screen tall. Long screens (dashboard, My Room, tenancy detail, FAQ) continue below the fold.
- Not captured:
  - Edit forms for a catalog item, an expense and a tenancy. They are the same forms as "new", pre-filled, and are opened by swiping a row right.
  - Swipe action panes, confirmation dialogs, bottom sheets other than the Rooms "Add" sheet, date pickers, the reject-payment reason dialog.
  - Email verification, guest edit, populated order screens, Free and Standard tier upsell states, loading skeletons and network-error states.
  - The Filipino language version of every screen.
  - The owner bills list filtered to overdue: opening it by link showed the unfiltered list, so that shot was dropped.
