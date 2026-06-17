import { Section } from "@/components/ui/Section";
import { Reveal } from "@/components/ui/Reveal";

const pains = [
  "Rent tracked in a notebook you can’t find at 11pm.",
  "GCash screenshots scattered across three group chats.",
  "“Did Room 4 pay?” — with no clean answer when it matters.",
];

export function Problem() {
  return (
    <Section
      className="py-24 sm:py-32"
      containerClassName="grid gap-10 lg:grid-cols-2 lg:gap-16"
    >
      <Reveal>
        <h2 className="text-balance font-serif text-display-sm font-semibold text-ink">
          Rent shouldn’t live in a notebook.
        </h2>
      </Reveal>

      <div>
        <Reveal>
          <p className="text-lg leading-relaxed text-ink-soft">
            Running a boarding house is a hundred small money decisions a month. When they live in
            paper, chat, and memory, things slip — and the awkward conversations all land on you.
          </p>
        </Reveal>

        <Reveal delay={0.1}>
          <ul className="mt-8 space-y-4">
            {pains.map((p) => (
              <li key={p} className="flex gap-3 text-ink">
                <span aria-hidden className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-clay" />
                <span>{p}</span>
              </li>
            ))}
          </ul>
        </Reveal>

        <Reveal delay={0.2}>
          <p className="mt-8 font-serif text-xl text-ink">
            StayNa puts all of it in one place — and keeps the receipts.
          </p>
        </Reveal>
      </div>
    </Section>
  );
}
