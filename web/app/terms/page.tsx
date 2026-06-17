import type { Metadata } from "next";
import { Section } from "@/components/ui/Section";

export const metadata: Metadata = {
  title: "Terms",
  description: "The terms of use for StayNa.",
};

export default function TermsPage() {
  return (
    <Section className="pb-24 pt-32" containerClassName="max-w-3xl">
      <h1 className="font-serif text-display-sm font-semibold text-ink">Terms of Use</h1>
      <p className="mt-3 text-sm text-ink-faint">Last updated: June 2026</p>

      <div className="mt-10 space-y-8 leading-relaxed text-ink-soft">
        <p>
          This page is a starting template and should be reviewed by counsel before launch. It
          summarizes the basics of using StayNa.
        </p>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Accounts</h2>
          <p className="mt-2">
            StayNa is offered to boarding-house owners by invitation while we onboard accounts
            carefully. You are responsible for the accuracy of the information you enter and for
            keeping your login credentials secure.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Plans &amp; payment</h2>
          <p className="mt-2">
            Free, Standard, and Pro tiers are described on the pricing section. Paid tiers are
            settled offline (e.g. GCash or bank transfer). If a paid tier lapses, rooms beyond your
            tier&apos;s limits may be locked — but rent generation and tenant payments are never
            blocked.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Acceptable use</h2>
          <p className="mt-2">
            Use StayNa only to manage your own boarding houses and tenancies, and in line with
            applicable laws. Do not misuse the service or attempt to access other owners&apos;
            data.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Contact</h2>
          <p className="mt-2">
            Questions about these terms? Email{" "}
            <a
              href="mailto:hello@stayna.app"
              className="text-clay underline-offset-4 hover:underline"
            >
              hello@stayna.app
            </a>
            .
          </p>
        </div>
      </div>
    </Section>
  );
}
