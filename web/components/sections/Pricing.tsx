import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Headline } from "@/components/ui/Headline";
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
    <Section id="pricing">
      <div className="max-w-3xl">
        <Headline>Honest pricing. Pay offline, like everything else.</Headline>
        <p className="mt-5 text-pretty text-lg">
          Start free with your first house. Upgrade only when you grow.
        </p>
      </div>

      <div className="mt-10 grid gap-3 lg:grid-cols-3">
        {tiers.map((t, i) => (
          <Reveal key={t.name} delay={i * 0.06} className="h-full">
            <div
              className={cn(
                "flex h-full flex-col rounded-3xl p-5 sm:p-7",
                t.highlight ? "bg-ink text-surface" : "bg-surface"
              )}
            >
              <div className="flex min-h-8 items-center justify-between gap-3">
                <h3 className="font-display text-title font-bold">{t.name}</h3>
                {t.highlight && (
                  <Badge className="bg-ink-raised text-surface">Most complete</Badge>
                )}
              </div>
              <div className="mt-5 flex items-baseline gap-2">
                <span className="font-display text-7xl font-bold leading-[0.85] tracking-hero tabular-nums">
                  {t.price}
                </span>
                <span className="text-sm">{t.cadence}</span>
              </div>
              <p className="mt-4 text-sm">{t.tagline}</p>
              <ul className="mt-5 flex-1 list-disc space-y-2 pl-5">
                {t.features.map((f) => (
                  <li key={f}>{f}</li>
                ))}
              </ul>
              {/* Pro carries the section's one accent button. */}
              <ButtonLink
                href="#request"
                variant={t.highlight ? "accent" : "ink"}
                className="mt-8 self-start"
              >
                Request access
              </ButtonLink>
            </div>
          </Reveal>
        ))}
      </div>

      <p className="mt-8 max-w-2xl text-pretty text-sm text-muted">
        No card needed. Pay via GCash or bank transfer — we’ll set up your account and tier for
        you. Moving from a notebook or spreadsheet? We’ll help you bring your records in.
      </p>
    </Section>
  );
}
