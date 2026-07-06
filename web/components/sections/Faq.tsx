import { Section } from "@/components/ui/Section";
import { Eyebrow } from "@/components/ui/Eyebrow";
import {
  Accordion,
  AccordionContent,
  AccordionItem,
  AccordionTrigger,
} from "@/components/ui/Accordion";

// Exported so app/page.tsx can build the FAQPage JSON-LD from the same data.
export const faqs = [
  {
    q: "Is StayNa only for the Philippines?",
    a: "It’s built for it — peso amounts, Asia/Manila due dates, and GCash or bank-transfer proofs. It works anywhere those fit the way you collect rent.",
  },
  {
    q: "Does StayNa process payments?",
    a: "No. Tenants pay you directly — GCash, bank transfer, or cash — and upload proof. You accept or reject. Your money goes straight to your own accounts; StayNa just keeps the record.",
  },
  {
    q: "What exactly is a Statement of Account?",
    a: "A formal, bank-style ledger for one tenant over any date range: opening balance, every charge and payment in order, and the closing balance — exported as a clean PDF. It’s a Pro feature, handy for disputes, taxes, or a tenant’s proof of history.",
  },
  {
    q: "Can I manage more than one boarding house?",
    a: "Yes. Free covers one house and up to five rooms; Standard covers up to five houses with unlimited rooms; Pro is unlimited.",
  },
  {
    q: "How do I get access?",
    a: "Request access below. While we’re growing, we onboard owners by invite: we set up your account and tier, then send you the Android app directly — no app store needed. You install one app and log in; there are no servers or systems for you to run.",
  },
  {
    q: "Is my data private?",
    a: "Yes. StayNa is a private tool for each owner. Tenants only ever see their own room and bills, and financial history is archived, never hard-deleted.",
  },
];

export function Faq() {
  return (
    <Section
      id="faq"
      className="py-24 sm:py-32"
      containerClassName="grid gap-12 lg:grid-cols-[0.8fr_1.2fr] lg:gap-16"
    >
      <div>
        <Eyebrow>Questions</Eyebrow>
        <h2 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          Good to know.
        </h2>
        <p className="mt-4 text-ink-soft">
          Can’t find it? Email{" "}
          <a
            href="mailto:hello@stayna.app"
            className="text-clay-press underline-offset-4 hover:underline"
          >
            hello@stayna.app
          </a>
          .
        </p>
      </div>

      <Accordion type="single" collapsible className="w-full border-t border-line">
        {faqs.map((f, i) => (
          <AccordionItem key={f.q} value={`item-${i}`}>
            <AccordionTrigger>{f.q}</AccordionTrigger>
            <AccordionContent>{f.a}</AccordionContent>
          </AccordionItem>
        ))}
      </Accordion>
    </Section>
  );
}
