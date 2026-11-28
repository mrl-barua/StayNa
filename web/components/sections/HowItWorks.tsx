import { Section } from "@/components/ui/Section";
import { Headline } from "@/components/ui/Headline";

const steps = [
  {
    title: "Set up your houses & rooms",
    body: "Add each boarding house, its rooms, capacity, and monthly rate — once.",
  },
  {
    title: "Invite tenants by code",
    body: "Create a tenant and share a short invite code; they register and link to their room.",
  },
  {
    title: "Collect rent & keep records",
    body: "Rent auto-bills, tenants pay with proof, and every peso stays accounted for.",
  },
];

export function HowItWorks() {
  return (
    <Section containerClassName="grid gap-10 lg:grid-cols-2 lg:gap-16">
      <Headline>Up and running in an afternoon.</Headline>

      <ol className="space-y-8">
        {steps.map((s, i) => (
          <li key={s.title}>
            <h3 className="font-display text-title font-bold">
              {i + 1}. {s.title}
            </h3>
            <p className="mt-2 text-lg leading-relaxed">{s.body}</p>
          </li>
        ))}
      </ol>
    </Section>
  );
}
