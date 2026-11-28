"use client";

import * as React from "react";
import { Check, ChevronDown, Loader2 } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Headline } from "@/components/ui/Headline";
import { Button } from "@/components/ui/Button";
import { cn } from "@/lib/utils";

type Status = "idle" | "submitting" | "success" | "error";

const houseOptions = ["1 boarding house", "2–5 boarding houses", "6 or more"];

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// The overdue pair as a chip, so it stays readable on the ink section.
const errorClasses =
  "ml-3 mt-2 inline-block rounded-2xl bg-overdue-bg px-3 py-1 text-small font-semibold text-overdue";

function fieldClasses(error?: string) {
  // White pill; the 2px edge turns accent on focus (overdue while invalid).
  return cn(
    "mt-2 block h-14 w-full rounded-full border-2 bg-surface px-6 text-ink transition-colors focus-visible:border-accent focus-visible:outline-none",
    error ? "border-overdue" : "border-transparent"
  );
}

interface FieldProps {
  label: string;
  name: string;
  type?: string;
  error?: string;
  autoComplete?: string;
  textarea?: boolean;
}

function Field({ label, name, type = "text", error, autoComplete, textarea }: FieldProps) {
  const errId = `${name}-err`;
  return (
    <div>
      <label htmlFor={name} className="block px-6 text-sm font-semibold">
        {label}
      </label>
      {textarea ? (
        <textarea
          id={name}
          name={name}
          rows={3}
          aria-invalid={!!error}
          aria-describedby={error ? errId : undefined}
          className={cn(fieldClasses(error), "h-auto rounded-3xl py-4")}
        />
      ) : (
        <input
          id={name}
          name={name}
          type={type}
          autoComplete={autoComplete}
          aria-invalid={!!error}
          aria-describedby={error ? errId : undefined}
          className={fieldClasses(error)}
        />
      )}
      {error && (
        <p id={errId} className={errorClasses}>
          {error}
        </p>
      )}
    </div>
  );
}

function SelectField({
  label,
  name,
  options,
  error,
}: {
  label: string;
  name: string;
  options: string[];
  error?: string;
}) {
  const errId = `${name}-err`;
  return (
    <div>
      <label htmlFor={name} className="block px-6 text-sm font-semibold">
        {label}
      </label>
      <div className="relative">
        <select
          id={name}
          name={name}
          defaultValue=""
          aria-invalid={!!error}
          aria-describedby={error ? errId : undefined}
          className={cn(fieldClasses(error), "appearance-none pr-12")}
        >
          <option value="" disabled>
            Select one
          </option>
          {options.map((o) => (
            <option key={o} value={o}>
              {o}
            </option>
          ))}
        </select>
        <ChevronDown
          aria-hidden
          className="pointer-events-none absolute right-5 top-1/2 mt-1 h-5 w-5 -translate-y-1/2 text-ink"
        />
      </div>
      {error && (
        <p id={errId} className={errorClasses}>
          {error}
        </p>
      )}
    </div>
  );
}

function SuccessPanel() {
  return (
    <div className="rounded-3xl bg-ink-raised p-5 sm:p-8">
      <span className="flex h-14 w-14 items-center justify-center rounded-full bg-paid-bg text-paid">
        <Check className="h-7 w-7" aria-hidden />
      </span>
      <h3 className="mt-5 font-display text-4xl font-bold tracking-display">Salamat!</h3>
      <p className="mt-3 max-w-xs">
        We’ve got your request. We’ll email you shortly to set up your account.
      </p>
    </div>
  );
}

export function WaitlistCta() {
  const [status, setStatus] = React.useState<Status>("idle");
  const [errors, setErrors] = React.useState<Record<string, string>>({});
  const [serverError, setServerError] = React.useState("");

  async function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setStatus("submitting");
    setErrors({});
    setServerError("");

    const form = e.currentTarget;
    const data = new FormData(form);
    const payload = {
      name: String(data.get("name") ?? "").trim(),
      email: String(data.get("email") ?? "").trim(),
      houses: String(data.get("houses") ?? ""),
      message: String(data.get("message") ?? "").trim(),
      company: String(data.get("company") ?? ""), // honeypot
    };

    const next: Record<string, string> = {};
    if (payload.name.length < 2) next.name = "Please enter your name.";
    if (!EMAIL_RE.test(payload.email)) next.email = "Please enter a valid email.";
    if (!payload.houses) next.houses = "Please choose one.";
    if (Object.keys(next).length) {
      setErrors(next);
      setStatus("idle");
      return;
    }

    try {
      const res = await fetch("/api/waitlist", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(payload),
      });
      if (res.status === 422) {
        const body = (await res.json()) as { errors?: Record<string, string> };
        setErrors(body.errors ?? {});
        setStatus("idle");
        return;
      }
      if (res.status === 429) {
        const body = (await res.json().catch(() => null)) as { error?: string } | null;
        setServerError(
          body?.error ?? "Too many requests — please wait a minute and try again."
        );
        setStatus("error");
        return;
      }
      if (!res.ok) throw new Error("Request failed");
      form.reset();
      setStatus("success");
    } catch {
      setServerError("Something went wrong. Please try again, or email hello@stayna.app.");
      setStatus("error");
    }
  }

  return (
    <Section
      id="request"
      className="bg-ink text-surface [&_a:focus-visible]:outline-surface [&_button:focus-visible]:outline-surface"
      containerClassName="grid gap-10 lg:grid-cols-2 lg:gap-20"
    >
      <div>
        <Headline>Request access</Headline>
        <p className="mt-5 max-w-md text-pretty text-lg">
          Tell us a little about your place. We’ll reach out to set up your account — usually
          within a couple of days.
        </p>
        <ul className="mt-6 list-disc space-y-2 pl-5">
          {[
            "No card or app store needed",
            "We help move your existing records",
            "Start free, upgrade only if you grow",
          ].map((x) => (
            <li key={x}>{x}</li>
          ))}
        </ul>
      </div>

      <div>
        {status === "success" ? (
          <SuccessPanel />
        ) : (
          <form onSubmit={onSubmit} noValidate className="space-y-4">
            <input
              type="text"
              name="company"
              tabIndex={-1}
              autoComplete="off"
              aria-hidden
              className="hidden"
            />
            <Field label="Your name" name="name" autoComplete="name" error={errors.name} />
            <Field
              label="Email"
              name="email"
              type="email"
              autoComplete="email"
              error={errors.email}
            />
            <SelectField
              label="How many boarding houses?"
              name="houses"
              options={houseOptions}
              error={errors.houses}
            />
            <Field
              label="Anything we should know? (optional)"
              name="message"
              textarea
              error={errors.message}
            />

            {serverError && <p className={cn(errorClasses, "ml-0 block")}>{serverError}</p>}

            <Button
              type="submit"
              variant="accent"
              className="w-full"
              disabled={status === "submitting"}
            >
              {status === "submitting" ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
                  Sending…
                </>
              ) : (
                "Request access"
              )}
            </Button>

            <p className="text-sm">
              Prefer email?{" "}
              <a href="mailto:hello@stayna.app" className="underline underline-offset-4">
                hello@stayna.app
              </a>
            </p>
          </form>
        )}
      </div>
    </Section>
  );
}
