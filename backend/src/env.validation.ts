/**
 * Boot-time environment validation for `ConfigModule.forRoot({ validate })`.
 * Deliberately dependency-free (no Joi/zod): two required keys and a
 * production sanity check don't warrant a schema library.
 *
 * Note there is intentionally no JWT_REFRESH_SECRET here — refresh tokens are
 * random 48-byte values stored as SHA-256 hashes, not JWTs, so no signing
 * secret exists for them.
 */
export function validateEnv(
  config: Record<string, unknown>,
): Record<string, unknown> {
  const required = ['DATABASE_URL', 'JWT_ACCESS_SECRET'] as const;
  const missing = required.filter((key) => !config[key]);
  if (missing.length > 0) {
    throw new Error(
      `Missing required environment variable(s): ${missing.join(', ')}`,
    );
  }

  // Optional knobs: absent/empty means "use the built-in default", but a
  // value that IS set must make sense — a typo'd TTL should fail the boot,
  // not silently fall back.
  const inviteTtl = config.INVITE_CODE_TTL_HOURS;
  if (inviteTtl !== undefined && inviteTtl !== '') {
    const hours = Number(inviteTtl);
    if (!Number.isInteger(hours) || hours <= 0) {
      throw new Error(
        `INVITE_CODE_TTL_HOURS must be a positive integer number of hours when set (got "${String(inviteTtl)}")`,
      );
    }
  }

  if (config.NODE_ENV === 'production') {
    // The committed .env templates ship "change-me-*" placeholders; booting
    // production with one still in place is always a mistake.
    const placeholders = required.filter((key) =>
      String(config[key]).includes('change-me'),
    );
    if (placeholders.length > 0) {
      throw new Error(
        `Refusing to start in production with placeholder secret(s): ${placeholders.join(', ')} (still set to a "change-me" template value)`,
      );
    }
  }

  return config;
}
