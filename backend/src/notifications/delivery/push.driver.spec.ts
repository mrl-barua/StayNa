// push.driver.spec.ts
jest.mock('firebase-admin/app', () => ({
  getApps: jest.fn(),
  initializeApp: jest.fn(),
  cert: jest.fn(),
  applicationDefault: jest.fn(),
}));
jest.mock('firebase-admin/messaging', () => ({
  getMessaging: jest.fn(),
}));

import { getApps, initializeApp, cert, applicationDefault } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { PushDriver } from './push.driver';

const ORIGINAL_ENV = process.env;

beforeEach(() => {
  process.env = { ...ORIGINAL_ENV };
  delete process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  delete process.env.GOOGLE_APPLICATION_CREDENTIALS;
  jest.clearAllMocks();
  (getApps as jest.Mock).mockReturnValue([]);
});

afterEach(() => {
  process.env = ORIGINAL_ENV;
});

describe('PushDriver — construction / enablement', () => {
  it('no env vars, getApps() empty → disabled; send() resolves [] without touching messaging', async () => {
    const driver = new PushDriver();
    expect(driver.enabled).toBe(false);
    expect(initializeApp).not.toHaveBeenCalled();

    const result = await driver.send(['t1'], { title: 't', body: 'b' });

    expect(result).toEqual([]);
    expect(getMessaging).not.toHaveBeenCalled();
  });

  it('getApps() already returns an existing app → reuses it (no initializeApp), enabled true', () => {
    const fakeApp = { name: 'existing' };
    (getApps as jest.Mock).mockReturnValue([fakeApp]);
    const fakeMessaging = { sendEachForMulticast: jest.fn() };
    (getMessaging as jest.Mock).mockReturnValue(fakeMessaging);

    const driver = new PushDriver();

    expect(initializeApp).not.toHaveBeenCalled();
    expect(getMessaging).toHaveBeenCalledWith(fakeApp);
    expect(driver.enabled).toBe(true);
  });

  it('FIREBASE_SERVICE_ACCOUNT_JSON set, getApps() empty → initializeApp called with cert(JSON.parse(json))', () => {
    process.env.FIREBASE_SERVICE_ACCOUNT_JSON = '{"project_id":"x"}';
    const sentinelCert = { sentinel: 'cert' };
    (cert as jest.Mock).mockReturnValue(sentinelCert);
    const fakeApp = { name: 'new-app' };
    (initializeApp as jest.Mock).mockReturnValue(fakeApp);
    (getMessaging as jest.Mock).mockReturnValue({ sendEachForMulticast: jest.fn() });

    const driver = new PushDriver();

    expect(cert).toHaveBeenCalledWith({ project_id: 'x' });
    expect(initializeApp).toHaveBeenCalledWith({ credential: sentinelCert });
    expect(getMessaging).toHaveBeenCalledWith(fakeApp);
    expect(driver.enabled).toBe(true);
  });

  it('GOOGLE_APPLICATION_CREDENTIALS set (no FIREBASE_SERVICE_ACCOUNT_JSON) → initializeApp called with applicationDefault()', () => {
    process.env.GOOGLE_APPLICATION_CREDENTIALS = '/path/to/creds.json';
    const sentinelDefault = { sentinel: 'default' };
    (applicationDefault as jest.Mock).mockReturnValue(sentinelDefault);
    const fakeApp = { name: 'new-app' };
    (initializeApp as jest.Mock).mockReturnValue(fakeApp);
    (getMessaging as jest.Mock).mockReturnValue({ sendEachForMulticast: jest.fn() });

    const driver = new PushDriver();

    expect(applicationDefault).toHaveBeenCalled();
    expect(initializeApp).toHaveBeenCalledWith({ credential: sentinelDefault });
    expect(driver.enabled).toBe(true);
  });

  it('constructor swallows a synchronous throw from getMessaging when credentials ARE configured → enabled false, no exception escapes', () => {
    process.env.GOOGLE_APPLICATION_CREDENTIALS = '/path/to/creds.json';
    (applicationDefault as jest.Mock).mockReturnValue({});
    (initializeApp as jest.Mock).mockReturnValue({ name: 'new-app' });
    (getMessaging as jest.Mock).mockImplementation(() => {
      throw new Error('boom');
    });

    let driver: PushDriver | undefined;
    expect(() => {
      driver = new PushDriver();
    }).not.toThrow();

    expect(driver!.enabled).toBe(false);
  });
});

describe('PushDriver.send()', () => {
  function buildEnabledDriver(sendEachForMulticast: jest.Mock) {
    (getApps as jest.Mock).mockReturnValue([{ name: 'existing' }]);
    (getMessaging as jest.Mock).mockReturnValue({ sendEachForMulticast });
    return new PushDriver();
  }

  it('happy path: sends to all tokens, prunes only registration-token-not-registered', async () => {
    const sendEachForMulticast = jest.fn().mockResolvedValue({
      responses: [
        { error: undefined },
        { error: { code: 'messaging/registration-token-not-registered' } },
      ],
    });
    const driver = buildEnabledDriver(sendEachForMulticast);

    const dead = await driver.send(['tok1', 'tok2'], { title: 't', body: 'b' });

    expect(dead).toEqual(['tok2']);
    expect(sendEachForMulticast).toHaveBeenCalledWith({
      tokens: ['tok1', 'tok2'],
      notification: { title: 't', body: 'b' },
      data: undefined,
    });
  });

  it('does not prune tokens for other error codes (e.g. messaging/internal-error)', async () => {
    const sendEachForMulticast = jest.fn().mockResolvedValue({
      responses: [{ error: { code: 'messaging/internal-error' } }],
    });
    const driver = buildEnabledDriver(sendEachForMulticast);

    const dead = await driver.send(['tok1'], { title: 't', body: 'b' });

    expect(dead).toEqual([]);
  });

  it('also prunes messaging/invalid-registration-token and messaging/invalid-argument', async () => {
    const sendEachForMulticast = jest.fn().mockResolvedValue({
      responses: [
        { error: { code: 'messaging/invalid-registration-token' } },
        { error: { code: 'messaging/invalid-argument' } },
      ],
    });
    const driver = buildEnabledDriver(sendEachForMulticast);

    const dead = await driver.send(['tok1', 'tok2'], { title: 't', body: 'b' });

    expect(dead).toEqual(['tok1', 'tok2']);
  });

  it('empty tokens array short-circuits without calling sendEachForMulticast', async () => {
    const sendEachForMulticast = jest.fn();
    const driver = buildEnabledDriver(sendEachForMulticast);

    const result = await driver.send([], { title: 't', body: 'b' });

    expect(result).toEqual([]);
    expect(sendEachForMulticast).not.toHaveBeenCalled();
  });
});
