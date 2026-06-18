import { Injectable, Logger } from '@nestjs/common';
import {
  App,
  applicationDefault,
  cert,
  getApps,
  initializeApp,
  ServiceAccount,
} from 'firebase-admin/app';
import { getMessaging, Messaging } from 'firebase-admin/messaging';

export interface PushMessage {
  title: string;
  body: string;
  /** FCM data payload — values must already be strings. */
  data?: Record<string, string>;
}

/**
 * FCM push via firebase-admin (modular SDK), env-gated. Enabled only when
 * credentials are present — FIREBASE_SERVICE_ACCOUNT_JSON (raw service-account
 * JSON) or GOOGLE_APPLICATION_CREDENTIALS (the default provider chain);
 * otherwise every send is a logged no-op. Returns the subset of tokens FCM
 * reports as permanently invalid so the caller can prune them.
 */
@Injectable()
export class PushDriver {
  private readonly logger = new Logger(PushDriver.name);
  private messaging: Messaging | null = null;

  constructor() {
    try {
      const app = this.initApp();
      if (!app) {
        this.logger.log('Push disabled (no Firebase credentials configured)');
        return;
      }
      this.messaging = getMessaging(app);
      this.logger.log('Push enabled (FCM)');
    } catch (e) {
      this.logger.error(`Push init failed; disabling: ${(e as Error).message}`);
      this.messaging = null;
    }
  }

  get enabled(): boolean {
    return this.messaging !== null;
  }

  /** Send to many tokens; returns the tokens FCM reports as dead (to prune). */
  async send(tokens: string[], message: PushMessage): Promise<string[]> {
    if (!this.messaging || tokens.length === 0) return [];
    const res = await this.messaging.sendEachForMulticast({
      tokens,
      notification: { title: message.title, body: message.body },
      data: message.data,
    });
    const dead: string[] = [];
    res.responses.forEach((r, i) => {
      const code = r.error?.code;
      if (
        code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token' ||
        code === 'messaging/invalid-argument'
      ) {
        dead.push(tokens[i]);
      }
    });
    return dead;
  }

  private initApp(): App | null {
    if (getApps().length) return getApps()[0];
    const json = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
    if (json) {
      return initializeApp({
        credential: cert(JSON.parse(json) as ServiceAccount),
      });
    }
    if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
      return initializeApp({ credential: applicationDefault() });
    }
    return null;
  }
}
