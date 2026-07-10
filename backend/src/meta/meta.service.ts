import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

/** Shape served by GET /meta/app-version — every field null when unset. */
export interface AppVersionPayload {
  minBuild: number | null;
  latestBuild: number | null;
  url: string | null;
}

/**
 * Parses an optional build-number env var. These vars are operator-managed
 * free text, so anything that isn't a plain positive integer (garbage, signs,
 * decimals, unsafe magnitudes) degrades to null — a broken value must never
 * lock every installed app out.
 */
export function parseBuildNumber(raw: unknown): number | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!/^\d+$/.test(trimmed)) return null;
  const value = Number(trimmed);
  return Number.isSafeInteger(value) && value > 0 ? value : null;
}

/**
 * Parses the optional download-URL env var. Only http(s) URLs pass — the app
 * hands this straight to a "open in browser" launcher, so any other scheme
 * (or free text) degrades to null and the client simply hides the button.
 */
export function parseDownloadUrl(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!/^https?:\/\/\S+$/i.test(trimmed)) return null;
  return trimmed;
}

/**
 * App-update gate metadata, read from optional env vars:
 * - APP_MIN_BUILD      — builds below this must update (blocking gate)
 * - APP_LATEST_BUILD   — builds below this see a dismissible prompt
 * - APP_DOWNLOAD_URL   — where "Update now" sends the user
 *
 * All optional and parsed defensively (invalid → null): with nothing set the
 * endpoint answers all-null and the app never gates.
 */
@Injectable()
export class MetaService {
  constructor(private readonly config: ConfigService) {}

  appVersion(): AppVersionPayload {
    return {
      minBuild: parseBuildNumber(this.config.get('APP_MIN_BUILD')),
      latestBuild: parseBuildNumber(this.config.get('APP_LATEST_BUILD')),
      url: parseDownloadUrl(this.config.get('APP_DOWNLOAD_URL')),
    };
  }
}
