import type { Metadata } from "next";
import Link from "next/link";
import { Section } from "@/components/ui/Section";

export const metadata: Metadata = {
  title: "Terms of Service",
  description:
    "The terms that govern use of the StayNa app and website: accounts, plans, acceptable use, content, and liability.",
};

export default function TermsPage() {
  return (
    <Section className="pb-24 pt-32" containerClassName="max-w-3xl">
      <h1 className="font-serif text-display-sm font-semibold text-ink">Terms of Service</h1>
      <p className="mt-3 text-sm text-ink-faint">Effective date: July 5, 2026</p>

      <div className="mt-10 space-y-8 leading-relaxed text-ink-soft">
        <p>
          These terms are the agreement between you and StayNa for using the StayNa app and this
          website. They are written to be read. By creating an account or using the service, you
          agree to them.
        </p>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">What StayNa is</h2>
          <p className="mt-2">
            StayNa is a management tool for boarding houses: rooms, tenancies, bills, payment
            records, maintenance tickets, and related records. StayNa is software only. We are not
            a party to any tenancy, lease, or rental agreement — those exist between the
            boarding-house owner and the tenant. We do not vet owners or tenants, and we do not
            guarantee that rent gets paid, that deposits are returned, or how either side behaves.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Accounts</h2>
          <p className="mt-2">
            StayNa is invite-only. Owner accounts are set up by the StayNa team — there is no
            self-signup. Tenants join their boarding house using an invite code from their owner.
            You agree to provide accurate information and keep it up to date, to keep your login
            credentials private, and to take responsibility for what happens under your account.
            If you believe your account has been compromised, email us right away.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Plans &amp; billing</h2>
          <p className="mt-2">
            Owners choose a tier — Free (₱0), Standard (₱99/month), or Pro (₱299/month) — as
            described in the{" "}
            <Link href="/#pricing" className="text-clay-press underline-offset-4 hover:underline">
              pricing section
            </Link>
            . Paid tiers are settled offline, for example by GCash or bank transfer, and recorded
            by the StayNa team. The app never charges a card, and there are no automatic renewal
            charges through the app. If a paid tier lapses, rooms beyond your tier&apos;s limits
            may be locked — but rent generation and tenant payments are never blocked.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">
            Payments between tenants &amp; owners
          </h2>
          <p className="mt-2">
            StayNa does not process, hold, or transfer money. Tenants pay their owner directly and
            upload proof of payment. The owner — not StayNa — reviews each proof and accepts or
            rejects it. We store the proof and the owner&apos;s decision, but we do not verify
            that a payment actually happened, and we are not responsible for payment disputes.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Acceptable use</h2>
          <p className="mt-2">
            Use StayNa lawfully, and only to manage boarding houses and tenancies you are genuinely
            part of. Do not upload unlawful, abusive, or deceptive content — including in payment
            proofs, tickets, photos, and comments. Do not try to access data that does not belong
            to your account, probe or disrupt the service, or use StayNa to harass anyone. We may
            remove content or suspend accounts that break these rules.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Your content</h2>
          <p className="mt-2">
            You own the data you put into StayNa: owners own the records they keep, and tenants own
            the content they upload. You give StayNa permission to host, store, process, and
            display that content — only as needed to run the service. You are responsible for what
            you upload and for the information you record about other people; if you record
            someone&apos;s identity details, make sure you are entitled to do so.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Service availability</h2>
          <p className="mt-2">
            We work to keep StayNa available and fast, but we do not promise uninterrupted or
            error-free service. Downtime for maintenance can happen, and features may change, be
            added, or be removed as the product evolves.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">
            Suspension &amp; ending your account
          </h2>
          <p className="mt-2">
            We may suspend or terminate an account that violates these terms, abuses the service,
            or creates risk for other users; where practical, we will warn you first. You can stop
            using StayNa at any time and ask us to close your account by email, and you can request
            an export of your data. Financial records are archived rather than erased, as explained
            in our{" "}
            <Link href="/privacy" className="text-clay-press underline-offset-4 hover:underline">
              Privacy Policy
            </Link>
            .
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">No warranties</h2>
          <p className="mt-2">
            StayNa is provided &quot;as is&quot; and &quot;as available&quot;. Records in StayNa
            reflect what users enter, and we do not guarantee they are accurate or complete. We do
            not promise the service will meet every requirement or be free of defects.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Limitation of liability</h2>
          <p className="mt-2">
            To the maximum extent permitted by law, StayNa is not liable for indirect or
            consequential losses such as lost profits or lost business; for disputes between owners
            and tenants, including unpaid rent, deposits, or the condition of a property; or for
            loss caused by events outside our reasonable control. Nothing in these terms limits
            liability that cannot be limited under Philippine law.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Governing law</h2>
          <p className="mt-2">
            These terms are governed by the laws of the Republic of the Philippines.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Changes to these terms</h2>
          <p className="mt-2">
            We may update these terms as StayNa evolves. The current version will always be posted
            here with its effective date, and we will take reasonable steps to flag significant
            changes to account holders. Continuing to use StayNa after a change takes effect means
            you accept the updated terms.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Contact</h2>
          <p className="mt-2">
            Questions about these terms? Email{" "}
            <a
              href="mailto:hello@stayna.app"
              className="text-clay-press underline-offset-4 hover:underline"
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
