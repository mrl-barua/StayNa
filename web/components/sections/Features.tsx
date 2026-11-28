import * as React from "react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { Headline } from "@/components/ui/Headline";
import { Badge } from "@/components/ui/Badge";
import { BillsCard, RoomsCard } from "@/components/mockups/ListCards";
import { PaymentReview } from "@/components/mockups/PaymentReview";
import { StatementCard } from "@/components/mockups/StatementCard";
import { TicketThread } from "@/components/mockups/TicketThread";
import { cn } from "@/lib/utils";

interface RowProps {
  eyebrow: string;
  title: string;
  body: string;
  points: string[];
  visual: React.ReactNode;
  pro?: boolean;
  flip?: boolean;
}

function FeatureRow({ eyebrow, title, body, points, visual, pro, flip }: RowProps) {
  return (
    <div className="grid items-center gap-10 lg:grid-cols-2 lg:gap-20">
      <div className={cn(flip && "lg:order-2")}>
        <div className="flex items-center gap-3">
          <Eyebrow>{eyebrow}</Eyebrow>
          {pro && <Badge tone="info">Pro</Badge>}
        </div>
        <Headline as="h3" max={3} className="mt-3">
          {title}
        </Headline>
        <p className="mt-5 text-pretty text-lg leading-relaxed">{body}</p>
        <ul className="mt-5 list-disc space-y-2 pl-5">
          {points.map((p) => (
            <li key={p}>{p}</li>
          ))}
        </ul>
      </div>

      <Reveal delay={0.1} className={cn(flip && "lg:order-1")}>
        {visual}
      </Reveal>
    </div>
  );
}

const more: { title: string; body: string; pro?: boolean }[] = [
  {
    title: "Invite-code onboarding",
    body: "Add a tenant, share a short code. They register and link straight to their room.",
  },
  {
    title: "Automatic reminders",
    body: "Due-date nudges and payment updates, in-app and on Manila time.",
  },
  {
    title: "Catalog ordering",
    body: "List drinking water, laundry, and house extras. Tenants order in the app, and it lands on their bill.",
    pro: true,
  },
  {
    title: "Arrears at a glance",
    body: "An aging report of who owes what, and for how long — exportable as PDF or CSV.",
    pro: true,
  },
  {
    title: "Your brand on their phones",
    body: "Pick a branding preset and your accent and theme carry into your tenants’ app.",
  },
  {
    title: "Guest tracking",
    body: "Add live-in guests; they count toward capacity and bill on their own line.",
  },
  {
    title: "Multi-house ready",
    body: "Run one boarding house or a dozen from a single owner account.",
  },
  {
    title: "Private by design",
    body: "Tenants see only their own room and bills. Money history is never hard-deleted.",
  },
];

export function Features() {
  return (
    <Section id="features">
      <div className="max-w-3xl">
        <Headline>Everything the house needs, in one calm app.</Headline>
        <p className="mt-5 text-pretty text-lg">
          From the first invite to the year-end statement — the whole tenancy, handled.
        </p>
      </div>

      <div className="mt-16 space-y-20 sm:mt-24 sm:space-y-28">
        <FeatureRow
          eyebrow="Rooms & occupancy"
          title="Set up houses, rooms, and who’s in them."
          body="Add each boarding house, its rooms, capacity, and monthly rate. Track the little things too — beds, aircon, fixtures — with photos and condition notes."
          points={[
            "Per-room rates and bed capacity",
            "Photo inventory with condition notes",
            "Occupancy at a glance — 2 of 3 beds",
          ]}
          visual={<RoomsCard />}
        />

        <FeatureRow
          flip
          eyebrow="Billing that runs itself"
          title="Rent bills appear on the due day. Every month."
          body="StayNa generates the monthly rent bill automatically. Add electricity, water, penalties, or guest fees in seconds — dated, fair, and clear to everyone."
          points={[
            "Automatic monthly rent on each tenancy’s due day",
            "One-off charges: electricity, water, penalties",
            "Guest fees billed on their own line",
          ]}
          visual={<BillsCard />}
        />

        <FeatureRow
          eyebrow="Proof-based payments"
          title="They pay the way they already do. You just approve."
          body="Tenants upload a GCash screenshot, bank receipt, or cash photo. You accept or reject with a reason. Partial payments are welcome — StayNa moves each bill from unpaid to partial to paid for you."
          points={[
            "Accept or reject against photo proof",
            "Partial payments tracked to the centavo",
            "No payment gateway — your money, your accounts",
          ]}
          visual={<PaymentReview />}
        />

        <FeatureRow
          flip
          eyebrow="Maintenance tickets"
          title="Repairs reported, tracked, and closed — in one thread."
          body="Tenants file a categorized request with photos. You reply in the thread and set the status, and everyone sees the same history — from open to resolved."
          points={[
            "Photo attachments on every request",
            "A comment thread between owner and tenant",
            "Statuses from open to in progress to resolved",
          ]}
          visual={<TicketThread />}
        />

        <FeatureRow
          pro
          eyebrow="Statement of Account"
          title="A formal ledger, exported as a clean PDF."
          body="For any tenant and any date range: opening balance, every charge and payment, running balance, closing balance — branded and ready to send. Built for disputes, taxes, or a tenant’s proof of history."
          points={[
            "Bank-style ledger for any date range",
            "One-tap PDF export with ₱ amounts and Manila dates",
            "Opening, running, and closing balances",
          ]}
          visual={<StatementCard />}
        />
      </div>

      <div className="mt-20 sm:mt-28">
        <Headline as="h3">And everything else the house needs.</Headline>
        <div className="mt-10 grid gap-x-8 gap-y-8 sm:grid-cols-2 lg:grid-cols-3">
          {more.map(({ title, body, pro }) => (
            <div key={title}>
              <div className="flex flex-wrap items-center gap-2">
                <h4 className="font-display text-title font-bold">{title}</h4>
                {pro && <Badge tone="info">Pro</Badge>}
              </div>
              <p className="mt-2 text-sm leading-relaxed text-muted">{body}</p>
            </div>
          ))}
        </div>
      </div>
    </Section>
  );
}
