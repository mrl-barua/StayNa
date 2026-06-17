import { Check, LayoutDashboard, Smartphone } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Eyebrow } from "@/components/ui/Eyebrow";

const cards = [
  {
    icon: LayoutDashboard,
    title: "For owners",
    points: [
      "A dashboard of every house, room, and tenant",
      "One-tap billing and instant payment review",
      "Formal SOA exports when you need them",
      "Maintenance tickets resolved in one thread",
      "Tier usage and upgrades, always visible",
    ],
  },
  {
    icon: Smartphone,
    title: "For tenants",
    points: [
      "Their room, bills, and full payment history",
      "Pay with a screenshot — no app store, no card",
      "Gentle reminders before rent is due",
      "A direct line for repairs and concerns",
      "See which rooms are vacant, and the price",
    ],
  },
];

export function OwnersTenants() {
  return (
    <Section className="py-24 sm:py-32">
      <div className="mx-auto max-w-2xl text-center">
        <Eyebrow>Two sides, one app</Eyebrow>
        <h2 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          Calm for you. Clear for them.
        </h2>
        <p className="mt-4 text-pretty text-lg text-ink-soft">
          The same app greets owners and tenants differently — each sees exactly what they need,
          and nothing they don’t.
        </p>
      </div>

      <div className="mt-14 grid gap-6 md:grid-cols-2">
        {cards.map(({ icon: Icon, title, points }, i) => (
          <Reveal key={title} delay={i * 0.08} className="h-full">
            <div className="h-full rounded-3xl border border-line bg-surface p-8 shadow-soft">
              <span className="inline-flex h-12 w-12 items-center justify-center rounded-2xl bg-clay-tint text-clay-press">
                <Icon className="h-6 w-6" aria-hidden />
              </span>
              <h3 className="mt-5 font-serif text-2xl font-semibold text-ink">{title}</h3>
              <ul className="mt-5 space-y-3">
                {points.map((p) => (
                  <li key={p} className="flex items-start gap-3 text-ink">
                    <Check className="mt-0.5 h-5 w-5 shrink-0 text-sage" aria-hidden />
                    <span>{p}</span>
                  </li>
                ))}
              </ul>
            </div>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}
