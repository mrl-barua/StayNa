import { INestApplication } from '@nestjs/common';

/**
 * Mirrors main.ts's app.setGlobalPrefix('v1', { exclude: ['health'] }) so e2e
 * specs exercise the real routing shape. A single shared helper — call it
 * from every spec's beforeAll, before app.init() — so the prefix can't drift
 * out of sync with production bootstrap.
 */
export function applyGlobalPrefix(app: INestApplication): void {
  app.setGlobalPrefix('v1', { exclude: ['health'] });
}
