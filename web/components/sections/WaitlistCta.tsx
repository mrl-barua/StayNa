"use client";

import * as React from "react";
import { Check, ChevronDown, Loader2 } from "lucide-react";
import { Section } from "@/components/ui/Section";
import { Button } from "@/components/ui/Button";
import { cn } from "@/lib/utils";

type Status = "idle" | "submitting" | "success" | "error";

const houseOptions = ["1 boarding house", "2–5 boarding houses", "6 or more"];

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function fieldClasses(error?: string) {
  return cn(
    "mt-2 w-full rounded-xl border bg-paper px-4 py-3 text-ink placeholder:text-ink-faint transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-clay/40",
    error ? "border-terracotta" : "border-line focus-visible:border-clay"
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
      <label htmlFor={name} className="block text-sm font-medium text-ink">
        {label}
      </label>
      {textarea ? (
        <textarea
          id={name}
          name={name}
          rows={3}
          aria-invalid={!!error}
          aria-describedby={error ? errId : undefined}
          className={fieldClasses(error)}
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
        <p id={errId} className="mt-1.5 text-sm text-terracotta">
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
      <label htmlFor={name} className="block text-sm font-medium text-ink">
        {label}
      </label>
      <div className="relative">
        <select
          id={name}
          name={name}
          defaultValue=""
          aria-invalid={!!error}
          aria-describedby={error ? errId : undefined}
          className={cn(fieldClasses(error), "appearance-none pr-10")}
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
          className="pointer-events-none absolute right-3 top-1/2 h-5 w-5 -translate-y-1/2 text-ink-soft"
        />
      </div>
      {error && (
        <p id={errId} className="mt-1.5 text-sm text-terracotta">
          {error}
        </p>
      )}
    </div>
  );
}

function SuccessPanel() {
  return (
    <div className="flex h-full flex-col items-center justify-center py-10 text-center">
      <span className="flex h-14 w-14 items-center justify-center rounded-full bg-sage/[0.16] text-sage">
        <Check className="h-7 w-7" aria-hidden />
      </span>
      <h3 className="mt-5 font-serif text-2xl font-semibold text-ink">Salamat!</h3>
      <p className="mt-2 max-w-xs text-ink-soft">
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
    <Section id="request" className="py-24 sm:py-32">
      <div className="overflow-hidden rounded-3xl border border-line shadow-soft">
        <div className="grid lg:grid-cols-2">
          {/* clay-press (not bright clay) so the sand copy passes WCAG AA (4.6:1). */}
          <div className="bg-clay-press px-8 py-12 sm:px-12">
            <h2 className="text-balance font-serif text-display-sm font-semibold text-sand">
              Request access
            </h2>
            <p className="mt-4 max-w-sm text-pretty text-sand">
              Tell us a little about your place. We’ll reach out to set up your account — usually
              within a couple of days.
            </p>
            <ul className="mt-8 space-y-3">
              {[
                "No card or app store needed",
                "We help move your existing records",
                "Start free, upgrade only if you grow",
              ].map((x) => (
                <li key={x} className="flex items-center gap-3 text-sand">
                  <Check className="h-5 w-5 shrink-0" aria-hidden />
                  {x}
                </li>
              ))}
            </ul>
          </div>

          <div className="bg-surface px-8 py-12 sm:px-12">
            {status === "success" ? (
              <SuccessPanel />
            ) : (
              <form onSubmit={onSubmit} noValidate className="space-y-5">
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

                {serverError && <p className="text-sm text-terracotta">{serverError}</p>}

                <Button type="submit" size="lg" className="w-full" disabled={status === "submitting"}>
                  {status === "submitting" ? (
                    <>
                      <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
                      Sending…
                    </>
                  ) : (
                    "Request access"
                  )}
                </Button>

                <p className="text-center text-xs text-ink-soft">
                  Prefer email?{" "}
                  <a
                    href="mailto:hello@stayna.app"
                    className="text-clay-press underline-offset-4 hover:underline"
                  >
                    hello@stayna.app
                  </a>
                </p>
              </form>
            )}
          </div>
        </div>
      </div>
    </Section>
  );
}
