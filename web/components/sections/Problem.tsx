import { Section } from "@/components/ui/Section";
import { Headline } from "@/components/ui/Headline";

const replaces = ["the rent notebook", "the spreadsheet", "the group chat"];

const pains = [
  "Rent tracked in a notebook you can’t find at 11pm.",
  "GCash screenshots scattered across three group chats.",
  "“Did Room 4 pay?” — with no clean answer when it matters.",
];

/** The butter statement: what StayNa stands in for. */
export function Statement() {
  return (
    <Section
      className="bg-butter"
      containerClassName="grid items-center gap-8 lg:grid-cols-[1.4fr_0.6fr] lg:gap-16"
    >
      <Headline>One calm app in place of three messy habits.</Headline>
      <ul className="space-y-2 text-lg font-medium">
        {replaces.map((label) => (
          <li key={label}>Replaces {label}</li>
        ))}
      </ul>
    </Section>
  );
}

export function Problem() {
  return (
    <Section containerClassName="grid gap-8 lg:grid-cols-2 lg:gap-16">
      <Headline>Rent shouldn’t live in a notebook.</Headline>

      <div>
        <p className="text-pretty text-lg leading-relaxed">
          Running a boarding house is a hundred small money decisions a month. When they live in
          paper, chat, and memory, things slip — and the awkward conversations all land on you.
        </p>
        <ul className="mt-6 list-disc space-y-2 pl-5">
          {pains.map((p) => (
            <li key={p}>{p}</li>
          ))}
        </ul>
        <p className="mt-6 text-lg font-semibold">
          StayNa puts all of it in one place — and keeps the receipts.
        </p>
      </div>
    </Section>
  );
}
