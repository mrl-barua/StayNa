import { MessageSquare, NotebookPen, Table2 } from "lucide-react";
import { Section } from "@/components/ui/Section";

const replaces = [
  { icon: NotebookPen, label: "the rent notebook" },
  { icon: Table2, label: "the spreadsheet" },
  { icon: MessageSquare, label: "the group chat" },
];

export function TrustStrip() {
  return (
    <Section
      className="mt-16 sm:mt-24"
      containerClassName="rounded-3xl border border-line bg-surface px-6 py-7 sm:px-10"
    >
      <div className="flex flex-col items-center gap-6 text-center md:flex-row md:justify-between md:gap-10 md:text-left">
        <p className="max-w-xs font-serif text-lg text-ink">
          One calm app in place of <span className="text-clay-press">three</span> messy habits.
        </p>
        <div className="flex flex-wrap items-center justify-center gap-x-8 gap-y-4">
          {replaces.map(({ icon: Icon, label }) => (
            <span key={label} className="inline-flex items-center gap-2 text-sm text-ink-soft">
              <Icon className="h-5 w-5 text-ink-faint" aria-hidden />
              Replaces {label}
            </span>
          ))}
        </div>
      </div>
    </Section>
  );
}
