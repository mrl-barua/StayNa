import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Headline } from "@/components/ui/Headline";
import { cn } from "@/lib/utils";

const cards = [
  {
    title: "For owners",
    ink: true,
    points: [
      "A dashboard of every house, room, and tenant",
      "One-tap billing and instant payment review",
      "Formal SOA exports when you need them",
      "Maintenance tickets resolved in one thread",
      "Tier usage and upgrades, always visible",
    ],
  },
  {
    title: "For tenants",
    ink: false,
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
    <Section>
      <div className="max-w-3xl">
        <Headline>Calm for you. Clear for them.</Headline>
        <p className="mt-5 text-pretty text-lg">
          The same app greets owners and tenants differently — each sees exactly what they need,
          and nothing they don’t.
        </p>
      </div>

      <div className="mt-10 grid gap-3 md:grid-cols-2">
        {cards.map(({ title, ink, points }, i) => (
          <Reveal key={title} delay={i * 0.08} className="h-full">
            <div
              className={cn(
                "h-full rounded-3xl p-5 sm:p-8",
                ink ? "bg-ink text-surface" : "bg-surface"
              )}
            >
              <h3 className="font-display text-title font-bold">{title}</h3>
              <ul className="mt-4 list-disc space-y-2 pl-5">
                {points.map((p) => (
                  <li key={p}>{p}</li>
                ))}
              </ul>
            </div>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}
