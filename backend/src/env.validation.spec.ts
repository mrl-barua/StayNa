import { validateEnv } from './env.validation';

const VALID = {
  DATABASE_URL: 'postgresql://stayna:s3cret@db:5432/boarding_house',
  JWT_ACCESS_SECRET: 'a-real-32-byte-hex-secret',
};

describe('validateEnv()', () => {
  it('returns the config untouched when the required keys are present', () => {
    const config = { ...VALID, EXTRA: 'kept' };
    expect(validateEnv(config)).toBe(config);
  });

  it.each([['DATABASE_URL'], ['JWT_ACCESS_SECRET']])(
    'throws when %s is missing (and names it)',
    (key) => {
      const config: Record<string, unknown> = { ...VALID };
      delete config[key];
      expect(() => validateEnv(config)).toThrow(key);
    },
  );

  it('throws when a required key is present but empty', () => {
    expect(() => validateEnv({ ...VALID, JWT_ACCESS_SECRET: '' })).toThrow(
      'JWT_ACCESS_SECRET',
    );
  });

  it('names every missing key at once', () => {
    expect(() => validateEnv({})).toThrow(/DATABASE_URL.*JWT_ACCESS_SECRET/);
  });

  it('production: rejects the committed "change-me" template placeholders', () => {
    expect(() =>
      validateEnv({
        ...VALID,
        JWT_ACCESS_SECRET: 'change-me-access',
        NODE_ENV: 'production',
      }),
    ).toThrow(/placeholder.*JWT_ACCESS_SECRET/);

    // A DATABASE_URL built from the template's change-me password is caught too.
    expect(() =>
      validateEnv({
        ...VALID,
        DATABASE_URL:
          'postgresql://stayna:change-me-to-a-strong-password@db:5432/boarding_house',
        NODE_ENV: 'production',
      }),
    ).toThrow(/placeholder.*DATABASE_URL/);
  });

  describe('INVITE_CODE_TTL_HOURS (optional)', () => {
    it('absent or empty → accepted (the service uses its default)', () => {
      expect(validateEnv({ ...VALID })).toMatchObject(VALID);
      expect(() =>
        validateEnv({ ...VALID, INVITE_CODE_TTL_HOURS: '' }),
      ).not.toThrow();
    });

    it('positive integer → accepted', () => {
      const config = { ...VALID, INVITE_CODE_TTL_HOURS: '48' };
      expect(validateEnv(config)).toBe(config);
    });

    it.each([['abc'], ['-5'], ['0'], ['1.5']])(
      'rejects %p at boot (and names the variable)',
      (value) => {
        expect(() =>
          validateEnv({ ...VALID, INVITE_CODE_TTL_HOURS: value }),
        ).toThrow(/INVITE_CODE_TTL_HOURS.*positive integer/);
      },
    );
  });

  it('outside production the placeholders are allowed (local dev uses them)', () => {
    const config = {
      ...VALID,
      JWT_ACCESS_SECRET: 'change-me-access',
      NODE_ENV: 'development',
    };
    expect(validateEnv(config)).toBe(config);
  });
});
