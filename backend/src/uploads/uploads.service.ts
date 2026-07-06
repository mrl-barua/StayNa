import {
  BadRequestException,
  Injectable,
  Logger,
  UnsupportedMediaTypeException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'crypto';
import { resolve } from 'path';
import { Readable } from 'stream';
import {
  LocalDiskStorageDriver,
  S3StorageDriver,
  StorageDriver,
} from './storage';

// Photos are compressed client-side before upload (DESIGN.md), so 8 MB is generous.
export const IMAGE_MAX_BYTES = 8 * 1024 * 1024;

const EXTENSION_BY_MIME: Record<string, string> = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
};

const MIME_BY_EXTENSION: Record<string, string> = {
  jpg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
};

const PNG_SIGNATURE = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
]);

/**
 * Does the buffer actually start with the magic bytes of the declared mime
 * type? The client-sent Content-Type is attacker-controlled, so the real
 * bytes are the arbiter — this blocks e.g. an HTML/SVG payload smuggled in as
 * "image/png" and later served back to a browser.
 *   JPEG: FF D8 FF · PNG: 89 50 4E 47 0D 0A 1A 0A · WEBP: "RIFF"...."WEBP"
 */
function matchesMagicBytes(buffer: Buffer, mimetype: string): boolean {
  switch (mimetype) {
    case 'image/jpeg':
      return (
        buffer.length >= 3 &&
        buffer[0] === 0xff &&
        buffer[1] === 0xd8 &&
        buffer[2] === 0xff
      );
    case 'image/png':
      return (
        buffer.length >= PNG_SIGNATURE.length &&
        buffer.subarray(0, PNG_SIGNATURE.length).equals(PNG_SIGNATURE)
      );
    case 'image/webp':
      return (
        buffer.length >= 12 &&
        buffer.subarray(0, 4).toString('latin1') === 'RIFF' &&
        buffer.subarray(8, 12).toString('latin1') === 'WEBP'
      );
    default:
      return false;
  }
}

@Injectable()
export class UploadsService {
  private readonly logger = new Logger(UploadsService.name);
  private readonly driver: StorageDriver;

  constructor(config: ConfigService) {
    // UPLOAD_BUCKET set → durable S3 (prod); unset → local disk (dev/CI/e2e).
    const bucket = config.get<string>('UPLOAD_BUCKET');
    this.driver = bucket
      ? new S3StorageDriver(bucket, config.get<string>('AWS_REGION'))
      : new LocalDiskStorageDriver(
          resolve(config.get<string>('UPLOAD_DIR') ?? './uploads'),
        );
  }

  /** Stores an uploaded image and returns its storage key, e.g. "proofs/<uuid>.jpg". */
  async saveImage(file: Express.Multer.File, subdir: string): Promise<string> {
    const extension = EXTENSION_BY_MIME[file.mimetype];
    if (!extension) {
      throw new UnsupportedMediaTypeException(
        'Only JPEG, PNG or WebP images are accepted',
      );
    }
    if (!matchesMagicBytes(file.buffer, file.mimetype)) {
      throw new BadRequestException(
        'File content does not match its declared image type',
      );
    }
    const key = `${subdir}/${randomUUID()}.${extension}`;
    await this.driver.put(key, file.buffer, file.mimetype);
    return key;
  }

  /** Opens a stored image for streaming back to an authorized client. */
  getStream(key: string): Promise<Readable> {
    return this.driver.getStream(key);
  }

  /**
   * Best-effort delete of a stored blob (replaced avatars, blobs orphaned by
   * a failed DB write). Failures are logged, never thrown — an undeleted blob
   * must not fail the caller's request.
   */
  async deleteImage(key: string): Promise<void> {
    try {
      await this.driver.delete(key);
    } catch (error) {
      this.logger.warn(
        `Failed to delete stored image "${key}": ${(error as Error).message}`,
      );
    }
  }

  contentType(path: string): string {
    const extension = path.slice(path.lastIndexOf('.') + 1).toLowerCase();
    return MIME_BY_EXTENSION[extension] ?? 'application/octet-stream';
  }
}
