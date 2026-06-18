import { execSync } from 'child_process';
import { existsSync, readFileSync } from 'fs';
import { join } from 'path';

/**
 * Jest globalSetup for e2e. Loads backend/.env.test if present (local dev), then
 * applies migrations to the test database. In CI no .env.test exists, so it uses
 * the workflow's DATABASE_URL (the postgres service). Guarded to a "_test" DB.
 */
export default function globalSetup(): void {
  const envPath = join(__dirname, '..', '.env.test');
  if (existsSync(envPath)) {
    for (const line of readFileSync(envPath, 'utf8').split('\n')) {
      const match = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
      if (!match) continue;
      let value = match[2].trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }
      process.env[match[1]] = value;
    }
  }

  const url = process.env.DATABASE_URL ?? '';
  if (!url.includes('_test')) {
    throw new Error(
      'E2E refuses to run: DATABASE_URL must point at a "_test" database',
    );
  }

  // Idempotent — brings the test DB schema up to date (CI already ran it; safe).
  execSync('npx prisma migrate deploy', { stdio: 'inherit' });
}
