import { Injectable, Logger } from '@nestjs/common';
import { createTransport, Transporter } from 'nodemailer';

export interface EmailAttachment {
  filename: string;
  content: Buffer;
}

export interface EmailMessage {
  subject: string;
  text: string;
  /** Optional file attachments (e.g. XLSX report exports) — nodemailer sends these natively. */
  attachments?: EmailAttachment[];
}

/**
 * Email fallback over SMTP (nodemailer), env-gated on SMTP_URL
 * (e.g. smtps://user:pass@smtp.example.com:465). Disabled — a logged no-op —
 * when unset. The From address is MAIL_FROM, else a sensible default.
 */
@Injectable()
export class EmailDriver {
  private readonly logger = new Logger(EmailDriver.name);
  private transport: Transporter | null = null;
  private readonly from =
    process.env.MAIL_FROM ?? 'StayNa <no-reply@stayna.app>';

  constructor() {
    const url = process.env.SMTP_URL;
    if (!url) {
      this.logger.log('Email disabled (SMTP_URL not set)');
      return;
    }
    this.transport = createTransport(url);
    this.logger.log('Email enabled (SMTP)');
  }

  get enabled(): boolean {
    return this.transport !== null;
  }

  async send(to: string, message: EmailMessage): Promise<void> {
    if (!this.transport) return;
    await this.transport.sendMail({
      from: this.from,
      to,
      subject: message.subject,
      text: message.text,
      attachments: message.attachments,
    });
  }
}
