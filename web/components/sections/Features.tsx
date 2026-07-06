import * as React from "react";
import {
  BarChart3,
  Bell,
  Building2,
  Check,
  KeyRound,
  Palette,
  ShieldCheck,
  ShoppingBag,
  Users,
} from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { Badge } from "@/components/ui/Badge";
import { PhoneFrame } from "@/components/ui/PhoneFrame";
import { BillsScreen } from "@/components/mockups/BillsScreen";
import { PaymentProofScreen } from "@/components/mockups/PaymentProofScreen";
import { SoaScreen } from "@/components/mockups/SoaScreen";
import { RoomCard } from "@/components/mockups/RoomCard";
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
    <div className="grid items-center gap-10 lg:grid-cols-2 lg:gap-16">
      <Reveal className={cn(flip && "lg:order-2")}>
        <div className="flex items-center gap-3">
          <Eyebrow>{eyebrow}</Eyebrow>
          {pro && <Badge tone="accent">Pro</Badge>}
        </div>
        <h3 className="mt-3 text-balance font-serif text-3xl font-semibold text-ink">{title}</h3>
        <p className="mt-4 text-pretty text-lg leading-relaxed text-ink-soft">{body}</p>
        <ul className="mt-6 space-y-3">
          {points.map((p) => (
            <li key={p} className="flex items-start gap-3 text-ink">
              <Check className="mt-0.5 h-5 w-5 shrink-0 text-sage" aria-hidden />
              <span>{p}</span>
            </li>
          ))}
        </ul>
      </Reveal>

      <Reveal delay={0.1} className={cn("flex justify-center", flip && "lg:order-1")}>
        {visual}
      </Reveal>
    </div>
  );
}

const more: { icon: React.ElementType; title: string; body: string; pro?: boolean }[] = [
  {
    icon: KeyRound,
    title: "Invite-code onboarding",
    body: "Add a tenant, share a short code. They register and link straight to their room.",
  },
  {
    icon: Bell,
    title: "Automatic reminders",
    body: "Due-date nudges and payment updates, in-app and on Manila time.",
  },
  {
    icon: ShoppingBag,
    title: "Catalog ordering",
    body: "List drinking water, laundry, and house extras. Tenants order in the app, and it lands on their bill.",
    pro: true,
  },
  {
    icon: BarChart3,
    title: "Arrears at a glance",
    body: "An aging report of who owes what, and for how long — exportable as PDF or CSV.",
    pro: true,
  },
  {
    icon: Palette,
    title: "Your brand on their phones",
    body: "Pick a branding preset and your accent and theme carry into your tenants’ app.",
  },
  {
    icon: Users,
    title: "Guest tracking",
    body: "Add live-in guests; they count toward capacity and bill on their own line.",
  },
  {
    icon: Building2,
    title: "Multi-house ready",
    body: "Run one boarding house or a dozen from a single owner account.",
  },
  {
    icon: ShieldCheck,
    title: "Private by design",
    body: "Tenants see only their own room and bills. Money history is never hard-deleted.",
  },
];

export function Features() {
  return (
    <Section id="features" className="py-24 sm:py-32">
      <div className="mx-auto max-w-2xl text-center">
        <Eyebrow>What’s inside</Eyebrow>
        <h2 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          Everything the house needs, in one calm app.
        </h2>
        <p className="mt-4 text-pretty text-lg text-ink-soft">
          From the first invite to the year-end statement — the whole tenancy, handled.
        </p>
      </div>

      <div className="mt-20 space-y-24">
        <FeatureRow
          eyebrow="Rooms & occupancy"
          title="Set up houses, rooms, and who’s in them."
          body="Add each boarding house, its rooms, capacity, and monthly rate. Track the little things too — beds, aircon, fixtures — with photos and condition notes."
          points={[
            "Per-room rates and bed capacity",
            "Photo inventory with condition notes",
            "Occupancy at a glance — 2 of 3 beds",
          ]}
          visual={
            <div className="w-full max-w-sm space-y-3 rounded-3xl border border-line bg-surface p-5 shadow-lift">
              <RoomCard />
              <div className="rounded-2xl border border-line bg-paper p-4">
                <p className="text-xs font-medium text-ink-soft">Room inventory</p>
                <div className="mt-2 flex flex-wrap gap-2">
                  {["1 bed frame", "1 aircon", "1 study desk", "2 chairs"].map((x) => (
                    <span
                      key={x}
                      className="rounded-full bg-sand px-2.5 py-1 text-xs text-ink-soft"
                    >
                      {x}
                    </span>
                  ))}
                </div>
              </div>
            </div>
          }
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
          visual={
            <PhoneFrame>
              <BillsScreen />
            </PhoneFrame>
          }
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
          visual={
            <PhoneFrame>
              <PaymentProofScreen />
            </PhoneFrame>
          }
        />

        <FeatureRow
          eyebrow="Maintenance tickets"
          title="Repairs reported, tracked, and closed — in one thread."
          body="Tenants file a categorized request with photos. You reply in the thread and set the status, and everyone sees the same history — from open to resolved."
          points={[
            "Photo attachments on every request",
            "A comment thread between owner and tenant",
            "Statuses from open to in progress to resolved",
          ]}
          visual={
            <div className="w-full max-w-sm space-y-3 rounded-3xl border border-line bg-surface p-5 shadow-lift">
              <TicketThread />
              <div className="flex items-center justify-between rounded-2xl border border-line bg-paper p-4">
                <p className="text-sm font-medium text-ink">Busted hallway bulb</p>
                <Badge tone="paid">Resolved</Badge>
              </div>
            </div>
          }
        />

        <FeatureRow
          flip
          pro
          eyebrow="Statement of Account"
          title="A formal ledger, exported as a clean PDF."
          body="For any tenant and any date range: opening balance, every charge and payment, running balance, closing balance — branded and ready to send. Built for disputes, taxes, or a tenant’s proof of history."
          points={[
            "Bank-style ledger for any date range",
            "One-tap PDF export with ₱ amounts and Manila dates",
            "Opening, running, and closing balances",
          ]}
          visual={
            <PhoneFrame>
              <SoaScreen />
            </PhoneFrame>
          }
        />
      </div>

      <div className="mt-24">
        <Reveal>
          <h3 className="text-center font-serif text-2xl font-semibold text-ink">
            And everything else the house needs.
          </h3>
        </Reveal>
        <div className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {more.map(({ icon: Icon, title, body, pro }, i) => (
            <Reveal key={title} delay={(i % 3) * 0.06} className="h-full">
              <div className="h-full rounded-2xl border border-line bg-surface p-6 shadow-soft transition-shadow hover:shadow-lift">
                <span className="inline-flex h-11 w-11 items-center justify-center rounded-xl bg-clay-tint text-clay-press">
                  <Icon className="h-5 w-5" aria-hidden />
                </span>
                <div className="mt-4 flex items-center gap-2">
                  <h4 className="font-medium text-ink">{title}</h4>
                  {pro && <Badge tone="accent">Pro</Badge>}
                </div>
                <p className="mt-1.5 text-sm leading-relaxed text-ink-soft">{body}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </Section>
  );
}
