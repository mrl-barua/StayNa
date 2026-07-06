import type { Metadata } from "next";
import { Section } from "@/components/ui/Section";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description:
    "What data StayNa collects from owners, tenants, and website visitors, how it is used, and your rights under the Philippine Data Privacy Act (RA 10173).",
};

export default function PrivacyPage() {
  return (
    <Section className="pb-24 pt-32" containerClassName="max-w-3xl">
      <h1 className="font-serif text-display-sm font-semibold text-ink">Privacy Policy</h1>
      <p className="mt-3 text-sm text-ink-faint">Effective date: July 5, 2026</p>

      <div className="mt-10 space-y-8 leading-relaxed text-ink-soft">
        <p>
          StayNa is a boarding-house management platform built for the Philippines. Owners use it
          to run their houses, rooms, and billing; tenants use it to see their own room, bills, and
          payment history. This policy explains, in plain language, what information StayNa
          collects, why, who can see it, and the choices you have. It covers the StayNa app and
          this website.
        </p>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Our role</h2>
          <p className="mt-2">
            Boarding-house owners manage their own tenants&apos; records. When an owner records
            tenancy, billing, or identity details about a tenant, the owner is in charge of that
            data, and StayNa processes it on the owner&apos;s behalf to provide the service. For
            data you give StayNa directly — your account details, or a waitlist submission on this
            website — StayNa is responsible for it.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">What we collect</h2>
          <p className="mt-2">What we hold depends on how you use StayNa.</p>

          <p className="mt-4 font-medium text-ink">If you are an owner</p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>
              Account details: name, email, phone number, and your password — stored only as a
              bcrypt hash, never as readable text.
            </li>
            <li>
              The records you create to run your houses: rooms, tenancies, bills, payment records,
              maintenance tickets, and optional guest records.
            </li>
            <li>Your subscription tier and its status.</li>
          </ul>

          <p className="mt-4 font-medium text-ink">If you are a tenant</p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>Account details: name, email, phone number, and a bcrypt-hashed password.</li>
            <li>
              Your tenancy record: room, rent amount, due dates, deposit and advance amounts, and
              move-in / move-out dates.
            </li>
            <li>
              Your bills and payment history, including payment-proof images you upload.
            </li>
            <li>Maintenance tickets you file, including photos and comments.</li>
            <li>
              Identity details your owner may choose to record about you, such as an ID type and
              number or a permanent address. These are optional and entered by the owner.
            </li>
          </ul>

          <p className="mt-4 font-medium text-ink">If you use the app</p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>A device push token, so we can deliver the notifications you have enabled.</li>
            <li>
              Error reports when something breaks, which can include technical details about your
              device and the action that failed. We use these only to keep StayNa working.
            </li>
          </ul>

          <p className="mt-4 font-medium text-ink">If you visit this website</p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>
              The waitlist form collects your name, email, and message so we can contact you about
              access.
            </li>
            <li>
              We use Vercel Web Analytics for aggregate page-view counts. It does not use cookies
              and does not track you across sites. This site has no advertising trackers.
            </li>
          </ul>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Why we use it</h2>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>
              To run the service: generate bills, record payments, track tenancies and tickets,
              and show each person the records that belong to them.
            </li>
            <li>
              To send notifications: transactional emails (such as invites and reminders) and push
              notifications, which you can turn off on your device.
            </li>
            <li>To keep StayNa working and secure: monitor errors, fix bugs, and prevent abuse.</li>
            <li>To respond when you contact us or join the waitlist.</li>
            <li>To keep records we are legally required to keep.</li>
          </ul>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Legal basis</h2>
          <p className="mt-2">
            The Philippine Data Privacy Act of 2012 (Republic Act 10173) requires a lawful basis
            for processing personal information. Ours are: <span className="text-ink">contract</span>{" "}
            — most processing exists to run the account you or your owner set up;{" "}
            <span className="text-ink">consent</span> — for things you opt into, like the waitlist
            and push notifications; and <span className="text-ink">legitimate interest</span> —
            keeping the service secure and fixing errors.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Who can see your data</h2>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>
              If you are a tenant, your records — tenancy, bills, payments, tickets — are visible
              to the owner of your boarding house. That is what the product is for.
            </li>
            <li>
              Tenants see only their own records. They cannot see other tenants&apos; bills or
              payment history.
            </li>
            <li>
              A small StayNa team administers the platform. Platform admins can see owner accounts
              and account data where needed for support.
            </li>
            <li>We do not sell personal data, and we do not share it with advertisers.</li>
          </ul>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Service providers we use</h2>
          <p className="mt-2">
            StayNa runs on infrastructure operated by other companies. They process data only as
            needed to provide their service to us:
          </p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>Amazon Web Services — hosting (EC2) and backups (S3).</li>
            <li>Sentry — error monitoring, so we can find and fix crashes.</li>
            <li>An email delivery (SMTP) provider — transactional emails such as invites.</li>
            <li>Firebase Cloud Messaging (Google) — push notifications to your device.</li>
            <li>Vercel — hosting for this website and its cookie-free, aggregate analytics.</li>
          </ul>
          <p className="mt-2">We may also disclose data where the law requires it.</p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Retention &amp; deletion</h2>
          <p className="mt-2">
            Billing and payment records are a ledger. When a tenancy ends or a record is deleted in
            the app, financial history is archived rather than erased, so accounts stay
            reconcilable and disputes can be settled later. To close your account, email{" "}
            <a
              href="mailto:hello@stayna.app"
              className="text-clay-press underline-offset-4 hover:underline"
            >
              hello@stayna.app
            </a>
            . We will deactivate the account and delete or anonymize the personal data we no longer
            need, keeping archived financial records where retention is justified. Waitlist
            submissions are kept until we no longer need them or you ask us to delete them.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Your rights</h2>
          <p className="mt-2">Under the Data Privacy Act, you can:</p>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>ask what data we hold about you and get a copy;</li>
            <li>have inaccurate data corrected;</li>
            <li>
              ask us to delete your data — we will, except the archived financial records described
              above;
            </li>
            <li>object to processing that is not needed to run your account;</li>
            <li>
              complain to the National Privacy Commission if you believe your rights have been
              violated.
            </li>
          </ul>
          <p className="mt-2">
            Email us to exercise any of these. We may ask you to verify your identity first, and if
            your request concerns records managed by your boarding-house owner, we may need to
            coordinate with them.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Security</h2>
          <ul className="mt-2 list-disc space-y-1.5 pl-5">
            <li>Traffic between your device and our servers is encrypted in transit.</li>
            <li>Passwords are stored only as bcrypt hashes — we cannot read them.</li>
            <li>
              Payment proofs and ticket photos are served only to accounts allowed to see them, not
              from public links.
            </li>
            <li>Access to production systems is limited to the people who operate StayNa.</li>
          </ul>
          <p className="mt-2">
            No online service can promise perfect security. If you find a vulnerability, please
            email us.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Children</h2>
          <p className="mt-2">
            StayNa is not directed at children, and we do not knowingly collect personal data from
            minors. If you believe a minor&apos;s data has been added to StayNa without proper
            authority, contact us and we will help resolve it.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Changes to this policy</h2>
          <p className="mt-2">
            We may update this policy as StayNa evolves. The current version will always be posted
            here with its effective date, and we will take reasonable steps to flag significant
            changes to account holders.
          </p>
        </div>

        <div>
          <h2 className="font-serif text-xl font-semibold text-ink">Contact</h2>
          <p className="mt-2">
            Questions, requests, or complaints about privacy? Email{" "}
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
