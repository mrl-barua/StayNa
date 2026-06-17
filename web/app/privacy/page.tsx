import type { Metadata } from "next";
import { Section } from "@/components/ui/Section";

export const metadata: Metadata = {
  title: "Privacy",
  description: "How StayNa handles owner and tenant data.",
};

export default function PrivacyPage() {
  return (
    <Section className="pb-24 pt-32" containerClassName="max-w-3xl">
      <h1 className="font-serif text-display-sm font-semibold text-ink">Privacy Policy</h1>
      <p className="mt-3 text-sm text-ink-faint">Last updated: June 2026</p>

      <div className="mt-10 space-y-8 leading-relaxed text-ink-soft">
        <p>
          This page is a starting template and should be reviewed by counsel before launch. It
          describes, in plain terms, how StayNa handles information.
        </p>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">What we store</h2>
          <p className="mt-2">
            StayNa stores the data an owner enters to run their boarding house: houses and rooms,
            tenancy details, bills and payments, payment-proof images, maintenance tickets, and
            basic profile fields (name, phone, optional ID reference). Each owner&apos;s data is
            private to that owner.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">What tenants can see</h2>
          <p className="mt-2">
            Tenants only ever see their own room, their own bills and payment history, and a
            vacancy list showing availability and price. They cannot see other tenants&apos;
            financial records.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Payments</h2>
          <p className="mt-2">
            StayNa does not process payments. Tenants pay owners directly (e.g. GCash, bank
            transfer, or cash) and upload proof. We store that proof and the owner&apos;s decision
            — we never touch your money.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Retention</h2>
          <p className="mt-2">
            Financial history is archived rather than hard-deleted, so records stay reconcilable
            even after a tenant moves out. You can request export or deletion of your account data
            by emailing us.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Contact</h2>
          <p className="mt-2">
            Questions about privacy? Email{" "}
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
