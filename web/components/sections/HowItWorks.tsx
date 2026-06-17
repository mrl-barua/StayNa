import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";
import { Eyebrow } from "@/components/ui/Eyebrow";

const steps = [
  {
    n: "01",
    title: "Set up your houses & rooms",
    body: "Add each boarding house, its rooms, capacity, and monthly rate — once.",
  },
  {
    n: "02",
    title: "Invite tenants by code",
    body: "Create a tenant and share a short invite code; they register and link to their room.",
  },
  {
    n: "03",
    title: "Collect rent & keep records",
    body: "Rent auto-bills, tenants pay with proof, and every peso stays accounted for.",
  },
];

export function HowItWorks() {
  return (
    <Section className="py-24 sm:py-32">
      <div className="max-w-2xl">
        <Eyebrow>How it works</Eyebrow>
        <h2 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          Up and running in an afternoon.
        </h2>
      </div>

      <div className="mt-14 grid gap-10 md:grid-cols-3 md:gap-8">
        {steps.map((s, i) => (
          <Reveal key={s.n} delay={i * 0.08}>
            <div>
              <span className="font-serif text-5xl font-semibold text-clay/30">{s.n}</span>
              <h3 className="mt-3 font-serif text-xl font-semibold text-ink">{s.title}</h3>
              <p className="mt-2 leading-relaxed text-ink-soft">{s.body}</p>
            </div>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}
