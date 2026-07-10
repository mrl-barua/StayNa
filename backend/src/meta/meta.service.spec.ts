import { Test, TestingModule } from '@nestjs/testing';
import { ConfigService } from '@nestjs/config';
import {
  MetaService,
  parseBuildNumber,
  parseDownloadUrl,
} from './meta.service';

describe('parseBuildNumber()', () => {
  // A broken operator value must degrade to null, never lock the app out.
  const cases: Array<[unknown, number | null]> = [
    ['42', 42],
    [' 42 ', 42],
    ['1', 1],
    [undefined, null],
    [null, null],
    ['', null],
    ['   ', null],
    ['0', null], // builds start at 1; 0 gates nothing
    ['-3', null],
    ['+3', null],
    ['3.5', null],
    ['1e3', null],
    ['abc', null],
    ['42abc', null],
    ['0x10', null],
    ['9007199254740993', null], // beyond Number.isSafeInteger
    [42 as unknown, null], // env vars are strings; anything else is unexpected
  ];

  it.each(cases)('parses %p -> %p', (raw, expected) => {
    expect(parseBuildNumber(raw)).toBe(expected);
  });
});

describe('parseDownloadUrl()', () => {
  const cases: Array<[unknown, string | null]> = [
    ['https://example.com/app.apk', 'https://example.com/app.apk'],
    ['http://example.com', 'http://example.com'],
    ['HTTPS://EXAMPLE.COM/APP', 'HTTPS://EXAMPLE.COM/APP'],
    ['  https://example.com  ', 'https://example.com'],
    [undefined, null],
    ['', null],
    ['   ', null],
    ['ftp://example.com', null],
    ['javascript:alert(1)', null],
    ['example.com/app', null], // scheme required
    ['https:// spaced.example.com', null],
    [123 as unknown, null],
  ];

  it.each(cases)('parses %p -> %p', (raw, expected) => {
    expect(parseDownloadUrl(raw)).toBe(expected);
  });
});

async function buildService(
  env: Record<string, string | undefined>,
): Promise<MetaService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      MetaService,
      {
        provide: ConfigService,
        useValue: { get: (key: string) => env[key] },
      },
    ],
  }).compile();
  return module.get<MetaService>(MetaService);
}

describe('MetaService.appVersion()', () => {
  it('returns all nulls when nothing is configured', async () => {
    const svc = await buildService({});
    expect(svc.appVersion()).toEqual({
      minBuild: null,
      latestBuild: null,
      url: null,
    });
  });

  it('returns the parsed values when all vars are set', async () => {
    const svc = await buildService({
      APP_MIN_BUILD: '3',
      APP_LATEST_BUILD: '7',
      APP_DOWNLOAD_URL: 'https://stayna.example/app',
    });
    expect(svc.appVersion()).toEqual({
      minBuild: 3,
      latestBuild: 7,
      url: 'https://stayna.example/app',
    });
  });

  it('degrades each invalid var to null independently', async () => {
    const svc = await buildService({
      APP_MIN_BUILD: 'not-a-number',
      APP_LATEST_BUILD: '9',
      APP_DOWNLOAD_URL: 'ftp://nope',
    });
    expect(svc.appVersion()).toEqual({
      minBuild: null,
      latestBuild: 9,
      url: null,
    });
  });
});
