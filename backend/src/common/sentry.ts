import * as Sentry from '@sentry/node';

let enabled = false;

/**
 * Initialize Sentry only when `SENTRY_DSN` is set — otherwise it stays a no-op
 * (same env-gated pattern as S3 uploads). Call once at boot, before app create.
 */
export function initSentry(): void {
  const dsn = process.env.SENTRY_DSN;
  if (!dsn) return;
  Sentry.init({
    dsn,
    environment: process.env.NODE_ENV ?? 'development',
    // Error reporting only by default; turn up to sample performance traces.
    tracesSampleRate: 0,
  });
  enabled = true;
}

/** Report an exception to Sentry when enabled; a safe no-op otherwise. */
export function captureException(
  error: unknown,
  context?: Record<string, unknown>,
): void {
  if (!enabled) return;
  Sentry.captureException(error, context ? { extra: context } : undefined);
}

export function sentryEnabled(): boolean {
  return enabled;
}
