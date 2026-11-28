import type { Metadata } from "next";
import Link from "next/link";
import { Section } from "@/components/ui/Section";
import { ButtonLink } from "@/components/ui/Button";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { Headline } from "@/components/ui/Headline";

export const metadata: Metadata = {
  title: "Get the app",
  description:
    "How to install the StayNa Android app. StayNa is invite-only: we send the app directly to onboarded owners and their tenants — no app store needed.",
};

const steps = [
  {
    title: "Get the app from us",
    body: "Once you’re onboarded, the StayNa team (or your boarding-house owner, if you’re a tenant) sends you the Android app as an APK file, along with your login details or invite code.",
  },
  {
    title: "Allow the install",
    body: "Open the APK on your Android phone. The first time, Android asks you to allow installs from that app (Chrome, Gmail, or your file manager) — sometimes called “unknown sources.” Allow it once, then continue.",
  },
  {
    title: "Install and open",
    body: "Tap Install, wait a moment, and open StayNa from your home screen. That’s the whole setup — there’s nothing else to configure.",
  },
  {
    title: "Log in",
    body: "Owners log in with the credentials from the StayNa team. Tenants register with the invite code their owner shares — it links you straight to your room.",
  },
];

export default function DownloadPage() {
  return (
    <Section
      className="pt-8 sm:pt-14"
      containerClassName="grid gap-12 lg:grid-cols-2 lg:gap-20"
    >
      <div>
        <Eyebrow>Get the app</Eyebrow>
        <Headline as="h1" max={4.5} className="mt-4">
          The StayNa app, for onboarded users.
        </Headline>
        <p className="mt-6 text-pretty text-lg leading-relaxed">
          StayNa is invite-only. The Android app isn’t on an app store yet — we send it directly to
          owners we’ve onboarded, and tenants get it through their owner. If that’s you, here’s how
          installation works.
        </p>

        <div className="mt-8 rounded-3xl bg-surface p-5 sm:p-8">
          <h2 className="font-display text-title font-bold">Need the app?</h2>
          <p className="mt-2 text-pretty">
            Onboarded but haven’t received your copy, or lost the file? Email us and we’ll send it
            over.
          </p>
          {/* A direct APK download link will live here once published. */}
          <ButtonLink
            href="mailto:hello@stayna.app?subject=StayNa%20app%20request"
            variant="accent"
            className="mt-5"
          >
            Request the app
          </ButtonLink>
          <p className="mt-5 text-sm text-muted">
            A Google Play listing is coming — installs will get even simpler.
          </p>
        </div>

        <p className="mt-6 text-sm">
          Not onboarded yet?{" "}
          <Link href="/#request" className="font-semibold underline underline-offset-4">
            Request access
          </Link>{" "}
          and we’ll set you up.
        </p>
      </div>

      <ol className="space-y-8">
        {steps.map(({ title, body }, i) => (
          <li key={title}>
            <h2 className="font-display text-title font-bold">
              {i + 1}. {title}
            </h2>
            <p className="mt-2 text-lg leading-relaxed">{body}</p>
          </li>
        ))}
      </ol>
    </Section>
  );
}
