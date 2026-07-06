import {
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
