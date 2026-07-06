import { NotFoundException } from '@nestjs/common';
import {
  DeleteObjectCommand,
  GetObjectCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { createReadStream, existsSync } from 'fs';
import { mkdir, rm, writeFile } from 'fs/promises';
import { dirname, resolve, sep } from 'path';
import { Readable } from 'stream';

/**
 * Pluggable blob storage for uploaded images. Keys are stable relative paths
 * like "proofs/<uuid>.jpg" — the same value persisted in the DB (proofPath,
 * photoPath, avatarPath), so swapping drivers needs no data migration.
 */
export interface StorageDriver {
  put(key: string, body: Buffer, contentType: string): Promise<void>;
  getStream(key: string): Promise<Readable>;
  /** Removes a stored blob; deleting a missing key is a no-op (idempotent). */
  delete(key: string): Promise<void>;
}

/** Local-disk storage — the default for dev, CI and e2e (no S3 required). */
export class LocalDiskStorageDriver implements StorageDriver {
  constructor(private readonly root: string) {}

  async put(key: string, body: Buffer, _contentType?: string): Promise<void> {
    const absolute = this.resolve(key);
    await mkdir(dirname(absolute), { recursive: true });
    await writeFile(absolute, body);
  }

  async getStream(key: string): Promise<Readable> {
    const absolute = this.resolve(key);
    if (!existsSync(absolute)) throw new NotFoundException('File not found');
    return createReadStream(absolute);
  }

  async delete(key: string): Promise<void> {
    // force: a missing file is not an error (idempotent delete).
    await rm(this.resolve(key), { force: true });
  }

  /** Resolve a key under the root, refusing anything that escapes it. */
  private resolve(key: string): string {
    const absolute = resolve(this.root, key);
    if (!absolute.startsWith(this.root + sep)) {
      throw new NotFoundException('File not found');
    }
    return absolute;
  }
}

/**
 * S3 object storage — durable, used in production when UPLOAD_BUCKET is set.
 * Credentials come from the default AWS provider chain (prefer an EC2 instance
 * IAM role); region falls back to that chain when AWS_REGION is unset.
 */
export class S3StorageDriver implements StorageDriver {
  private readonly client: S3Client;

  constructor(
    private readonly bucket: string,
    region?: string,
  ) {
    this.client = new S3Client(region ? { region } : {});
  }

  async put(key: string, body: Buffer, contentType: string): Promise<void> {
    await this.client.send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        Body: body,
        ContentType: contentType,
      }),
    );
  }

  async getStream(key: string): Promise<Readable> {
    try {
      const result = await this.client.send(
        new GetObjectCommand({ Bucket: this.bucket, Key: key }),
      );
      return result.Body as Readable;
    } catch (error) {
      const err = error as {
        name?: string;
        $metadata?: { httpStatusCode?: number };
      };
      if (err.name === 'NoSuchKey' || err.$metadata?.httpStatusCode === 404) {
        throw new NotFoundException('File not found');
      }
      throw error;
    }
  }

  async delete(key: string): Promise<void> {
    // S3 DeleteObject succeeds for missing keys, so this is idempotent too.
    await this.client.send(
      new DeleteObjectCommand({ Bucket: this.bucket, Key: key }),
    );
  }
}
