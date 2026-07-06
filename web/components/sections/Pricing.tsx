import { Check } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { ButtonLink } from "@/components/ui/Button";
import { Badge } from "@/components/ui/Badge";
import { cn } from "@/lib/utils";

// Exported so app/page.tsx can build the SoftwareApplication JSON-LD offers
// from the same data. `amount` is the numeric monthly price in PHP.
export const tiers = [
  {
    name: "Free",
    price: "₱0",
    amount: 0,
    cadence: "/month",
    tagline: "For your first boarding house.",
    features: [
      "1 boarding house",
      "Up to 5 rooms",
      "Automated billing & reminders",
      "Proof-based payments",
      "Tickets, inventory & guests",
    ],
    highlight: false,
  },
  {
    name: "Standard",
    price: "₱99",
    amount: 99,
    cadence: "/month",
    tagline: "For a growing portfolio.",
    features: ["Up to 5 boarding houses", "Unlimited rooms", "Everything in Free"],
    highlight: false,
  },
  {
    name: "Pro",
    price: "₱299",
    amount: 299,
    cadence: "/month",
    tagline: "For full control and formal records.",
    features: [
      "Unlimited houses & rooms",
      "Everything in Standard",
      "Statement of Account — PDF export",
      "Arrears aging report — PDF & CSV export",
      "In-app catalog ordering",
    ],
    highlight: true,
  },
];

export function Pricing() {
  return (
    <Section id="pricing" className="py-24 sm:py-32">
      <div className="mx-auto max-w-2xl text-center">
        <Eyebrow>Pricing</Eyebrow>
        <h2 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          Honest pricing. Pay offline, like everything else.
        </h2>
        <p className="mt-4 text-pretty text-lg text-ink-soft">
          Start free with your first house. Upgrade only when you grow.
        </p>
      </div>

      <div className="mt-14 grid gap-6 lg:grid-cols-3">
        {tiers.map((t, i) => (
          <Reveal key={t.name} delay={i * 0.06} className="h-full">
            <div
              className={cn(
                "flex h-full flex-col rounded-3xl border p-8",
                t.highlight
                  ? "border-clay bg-clay-tint/40 shadow-lift"
                  : "border-line bg-surface shadow-soft"
              )}
            >
              <div className="flex items-center justify-between">
                <h3 className="font-serif text-xl font-semibold text-ink">{t.name}</h3>
                {t.highlight && <Badge tone="accent">Most complete</Badge>}
              </div>
              <p className="mt-2 text-sm text-ink-soft">{t.tagline}</p>
              <div className="mt-6 flex items-baseline gap-1">
                <span className="tnum font-serif text-4xl font-semibold text-ink">{t.price}</span>
                <span className="text-sm text-ink-soft">{t.cadence}</span>
              </div>
              <ul className="mt-6 flex-1 space-y-3">
                {t.features.map((f) => (
                  <li key={f} className="flex items-start gap-2.5 text-sm text-ink">
                    <Check className="mt-0.5 h-4 w-4 shrink-0 text-sage" aria-hidden />
                    <span>{f}</span>
                  </li>
                ))}
              </ul>
              <ButtonLink
                href="#request"
                variant={t.highlight ? "primary" : "secondary"}
                className="mt-8 w-full"
              >
                Request access
              </ButtonLink>
            </div>
          </Reveal>
        ))}
      </div>

      <Reveal>
        <p className="mx-auto mt-10 max-w-2xl text-pretty text-center text-sm text-ink-soft">
          No card needed. Pay via GCash or bank transfer — we’ll set up your account and tier for
          you. Moving from a notebook or spreadsheet? We’ll help you bring your records in.
        </p>
      </Reveal>
    </Section>
  );
}
