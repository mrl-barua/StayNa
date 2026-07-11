import { NextResponse } from "next/server";

export const runtime = "nodejs";

interface Payload {
  name?: string;
  email?: string;
  houses?: string;
  message?: string;
  company?: string; // honeypot
}

interface Lead {
  name: string;
  email: string;
  houses: string;
  message: string;
  at: string;
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Length caps, enforced BEFORE anything is forwarded to the backend,
// webhook, or email provider.
const MAX_LEN = {
  name: 100,
  email: 254, // RFC 5321 practical maximum
  houses: 60, // longest legit option is ~20 chars
  message: 2000,
} as const;

/* Per-IP rate limiting — simple in-memory sliding window.
   LIMITATION: this state lives inside one serverless instance. On Vercel each
   warm instance (and each region, if ever multi-region) counts independently,
   and counts reset on cold starts — fine as a tar pit for a single-region
   marketing form, but switch to a shared store (e.g. Upstash/KV) if this ever
   needs to be airtight. */
const WINDOW_MS = 10 * 60 * 1000; // 10 minutes
const MAX_PER_WINDOW = 5;
const hits = new Map<string, number[]>();

function clientIp(req: Request): string {
  // Vercel sets x-forwarded-for; the first entry is the client.
  const fwd = req.headers.get("x-forwarded-for");
  if (fwd) return fwd.split(",")[0].trim();
  return req.headers.get("x-real-ip") ?? "unknown";
}

function isRateLimited(ip: string): boolean {
  const now = Date.now();
  const recent = (hits.get(ip) ?? []).filter((t) => now - t < WINDOW_MS);
  if (recent.length >= MAX_PER_WINDOW) {
    hits.set(ip, recent);
    return true;
  }
  recent.push(now);
  hits.set(ip, recent);
  // Opportunistic cleanup so the map cannot grow without bound.
  if (hits.size > 5000) {
    hits.forEach((times, key) => {
      if (times.every((t) => now - t >= WINDOW_MS)) hits.delete(key);
    });
  }
  return false;
}

export async function POST(req: Request) {
  if (isRateLimited(clientIp(req))) {
    return NextResponse.json(
      { error: "Too many requests from your connection — please wait a few minutes and try again, or email hello@stayna.app." },
      { status: 429 }
    );
  }

  let body: Payload;
  try {
    body = (await req.json()) as Payload;
  } catch {
    return NextResponse.json({ error: "Invalid request." }, { status: 400 });
  }

  // Honeypot: a filled hidden field means a bot. Accept silently, deliver nothing.
  if (body.company && body.company.trim() !== "") {
    return NextResponse.json({ ok: true });
  }

  const name = (body.name ?? "").trim();
  const email = (body.email ?? "").trim();
  const houses = (body.houses ?? "").trim();
  const message = (body.message ?? "").trim();

  const errors: Record<string, string> = {};
  if (name.length < 2) errors.name = "Please enter your name.";
  else if (name.length > MAX_LEN.name)
    errors.name = `Please keep your name under ${MAX_LEN.name} characters.`;
  if (!EMAIL_RE.test(email) || email.length > MAX_LEN.email)
    errors.email = "Please enter a valid email.";
  if (!houses) errors.houses = "Please choose one.";
  else if (houses.length > MAX_LEN.houses) errors.houses = "Please choose one.";
  if (message.length > MAX_LEN.message)
    errors.message = `Please keep your message under ${MAX_LEN.message} characters.`;
  if (Object.keys(errors).length > 0) {
    return NextResponse.json({ errors }, { status: 422 });
  }

  const lead: Lead = { name, email, houses, message, at: new Date().toISOString() };

  // Best-effort: persist the lead to the StayNa backend. Server-to-server call
  // (runtime nodejs), so no CORS concern. Must never fail the user request.
  try {
    await persist({ name, email, houses, message });
  } catch (err) {
    console.error("[waitlist] persist failed:", err);
  }

  // Best-effort: secondary notification (webhook / Resend / log). Independent
  // of persistence and likewise never fails the user-facing request.
  try {
    await deliver(lead);
  } catch (err) {
    // The lead is still captured in logs; never fail the user-facing request on delivery.
    console.error("[waitlist] delivery failed:", err);
  }

  return NextResponse.json({ ok: true });
}

async function persist(lead: Pick<Lead, "name" | "email" | "houses" | "message">): Promise<void> {
  const apiUrl = process.env.WAITLIST_API_URL;
  // No backend configured (dev fallback): skip persistence silently.
  if (!apiUrl) return;

  const res = await fetch(`${apiUrl}/v1/waitlist`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(lead),
  });
  if (!res.ok) throw new Error(`backend responded ${res.status}`);
}

async function deliver(lead: Lead): Promise<void> {
  const webhook = process.env.WAITLIST_WEBHOOK_URL;
  const resendKey = process.env.RESEND_API_KEY;
  const to = process.env.WAITLIST_TO;
  const from = process.env.WAITLIST_FROM ?? "StayNa <onboarding@resend.dev>";

  const summary = `New StayNa access request — ${lead.name} <${lead.email}> · ${lead.houses}${
    lead.message ? ` · "${lead.message}"` : ""
  }`;

  // Option A — webhook (Slack/Discord/Make/Zapier).
  if (webhook) {
    const res = await fetch(webhook, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ text: summary, lead }),
    });
    if (!res.ok) throw new Error(`webhook responded ${res.status}`);
    return;
  }

  // Option B — email via Resend.
  if (resendKey && to) {
    const res = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        authorization: `Bearer ${resendKey}`,
        "content-type": "application/json",
      },
      body: JSON.stringify({
        from,
        to,
        subject: `StayNa access request — ${lead.name}`,
        text: [
          `Name: ${lead.name}`,
          `Email: ${lead.email}`,
          `Boarding houses: ${lead.houses}`,
          `Message: ${lead.message || "—"}`,
          `Received: ${lead.at}`,
        ].join("\n"),
      }),
    });
    if (!res.ok) throw new Error(`resend responded ${res.status}`);
    return;
  }

  // Dev fallback — no delivery configured. Log so the lead isn't lost locally.
  console.log(
    "[waitlist] new lead (set WAITLIST_WEBHOOK_URL or RESEND_API_KEY to deliver):",
    lead
  );
}
