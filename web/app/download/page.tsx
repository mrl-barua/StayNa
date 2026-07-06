import type { Metadata } from "next";
import Link from "next/link";
import { KeyRound, Mail, Settings2, Smartphone } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Eyebrow } from "@/components/ui/Eyebrow";
import { ButtonLink } from "@/components/ui/Button";

export const metadata: Metadata = {
  title: "Get the app",
  description:
    "How to install the StayNa Android app. StayNa is invite-only: we send the app directly to onboarded owners and their tenants — no app store needed.",
};

const steps = [
  {
    icon: Mail,
    title: "Get the app from us",
    body: "Once you’re onboarded, the StayNa team (or your boarding-house owner, if you’re a tenant) sends you the Android app as an APK file, along with your login details or invite code.",
  },
  {
    icon: Settings2,
    title: "Allow the install",
    body: "Open the APK on your Android phone. The first time, Android asks you to allow installs from that app (Chrome, Gmail, or your file manager) — sometimes called “unknown sources.” Allow it once, then continue.",
  },
  {
    icon: Smartphone,
    title: "Install and open",
    body: "Tap Install, wait a moment, and open StayNa from your home screen. That’s the whole setup — there’s nothing else to configure.",
  },
  {
    icon: KeyRound,
    title: "Log in",
    body: "Owners log in with the credentials from the StayNa team. Tenants register with the invite code their owner shares — it links you straight to your room.",
  },
];

export default function DownloadPage() {
  return (
    <>
      <Section className="pb-16 pt-32" containerClassName="max-w-2xl">
        <Eyebrow>Get the app</Eyebrow>
        <h1 className="mt-4 text-balance font-serif text-display-sm font-semibold text-ink">
          The StayNa app, for onboarded users.
        </h1>
        <p className="mt-4 text-pretty text-lg leading-relaxed text-ink-soft">
          StayNa is invite-only. The Android app isn’t on an app store yet — we send it directly to
          owners we’ve onboarded, and tenants get it through their owner. If that’s you, here’s how
          installation works.
        </p>
      </Section>

      <Section className="pb-16" containerClassName="max-w-2xl">
        <ol className="space-y-4">
          {steps.map(({ icon: Icon, title, body }, i) => (
            <li
              key={title}
              className="flex gap-4 rounded-2xl border border-line bg-surface p-6 shadow-soft"
            >
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-clay-tint text-clay-press">
                <Icon className="h-5 w-5" aria-hidden />
              </span>
              <div>
                <h2 className="font-medium text-ink">
                  <span className="text-ink-soft">{i + 1}. </span>
                  {title}
                </h2>
                <p className="mt-1.5 text-sm leading-relaxed text-ink-soft">{body}</p>
              </div>
            </li>
          ))}
        </ol>

        <div className="mt-10 rounded-3xl border border-line bg-surface p-8 text-center shadow-soft">
          <h2 className="font-serif text-2xl font-semibold text-ink">Need the app?</h2>
          <p className="mx-auto mt-2 max-w-md text-pretty text-ink-soft">
            Onboarded but haven’t received your copy, or lost the file? Email us and we’ll send it
            over.
          </p>
          <div className="mt-6 flex justify-center">
            {/* A direct APK download link will live here once published. */}
            <ButtonLink href="mailto:hello@stayna.app?subject=StayNa%20app%20request" size="lg">
              <Mail className="h-4 w-4" aria-hidden />
              Request the app
            </ButtonLink>
          </div>
          <p className="mt-4 text-sm text-ink-soft">
            A Google Play listing is coming — installs will get even simpler.
          </p>
        </div>

        <p className="mt-10 text-center text-sm text-ink-soft">
          Not onboarded yet?{" "}
          <Link href="/#request" className="text-clay-press underline-offset-4 hover:underline">
            Request access
          </Link>{" "}
          and we’ll set you up.
        </p>
      </Section>
    </>
  );
}
