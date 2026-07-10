import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Cron } from '@nestjs/schedule';
import { existsSync } from 'fs';
import { readdir, rm, stat } from 'fs/promises';
import { join, relative, resolve, sep } from 'path';
import { withCronLock } from '../common/cron-lock';
import { PrismaService } from '../prisma/prisma.service';

/**
 * A file must be at least this old (mtime) before it can be collected. Uploads
 * write the blob BEFORE the DB row (uploads.service / files.controller), so a
 * fresh unreferenced file may simply be mid-request — or belong to a
 * transaction that will commit momentarily. 48h is far beyond any request
 * lifetime while still bounding how long a leaked blob lingers.
 */
export const ORPHAN_MIN_AGE_MS = 48 * 60 * 60 * 1000;

/**
 * Daily garbage collection of orphaned upload blobs: files sitting in the
 * storage root that no DB row references anymore (e.g. the blob was written
 * but the subsequent DB insert failed, or a best-effort delete was lost).
 *
 * Local-disk driver only. The S3 driver (UPLOAD_BUCKET set) is skipped with a
 * log line: the StorageDriver interface has no list primitive, and bucket-wide
 * ListObjects sweeps belong to an S3 lifecycle rule, not app code.
 *
 * Re-runnable by construction (pure "unreferenced AND old" predicate) and
 * advisory-locked so a second API instance skips instead of double-running.
 */
@Injectable()
export class UploadGcCron {
  private readonly logger = new Logger(UploadGcCron.name);
  private readonly bucket: string | undefined;
  private readonly root: string;

  constructor(
    private readonly prisma: PrismaService,
    config: ConfigService,
  ) {
    // Mirrors the driver selection in uploads.service.ts: UPLOAD_BUCKET set →
    // S3 (skip), unset → local disk rooted at UPLOAD_DIR.
    this.bucket = config.get<string>('UPLOAD_BUCKET');
    this.root = resolve(config.get<string>('UPLOAD_DIR') ?? './uploads');
  }

  // 04:30 Manila — right after the 04:00 retention cron, still off-peak.
  @Cron('30 4 * * *', { timeZone: 'Asia/Manila' })
  async collect() {
    if (this.bucket) {
      this.logger.log(
        'Upload GC skipped: S3 storage in use — configure a bucket lifecycle rule instead',
      );
      return;
    }
    await withCronLock(this.prisma, 'upload-gc', () => this.runGc());
  }

  private async runGc() {
    if (!existsSync(this.root)) {
      this.logger.log(`Upload GC: storage root ${this.root} missing — nothing to scan`);
      return;
    }

    const referenced = await this.referencedKeys();
    const files = await this.listFiles(this.root);
    const cutoffMs = Date.now() - ORPHAN_MIN_AGE_MS;

    let deleted = 0;
    let tooFresh = 0;
    for (const absolute of files) {
      // DB stores forward-slash keys ("proofs/<uuid>.jpg"); normalize the
      // platform separator before comparing.
      const key = relative(this.root, absolute).split(sep).join('/');
      if (referenced.has(key)) continue;
      try {
        const info = await stat(absolute);
        if (info.mtimeMs > cutoffMs) {
          tooFresh++; // possibly mid-upload — next run gets it if still orphaned
          continue;
        }
        await rm(absolute, { force: true });
        deleted++;
      } catch (error) {
        // Never let one bad file abort the sweep (e.g. deleted concurrently).
        this.logger.warn(
          `Upload GC: failed on "${key}": ${(error as Error).message}`,
        );
      }
    }

    this.logger.log(
      `Upload GC: scanned ${files.length} file(s) against ` +
        `${referenced.size} DB reference(s) — deleted ${deleted} orphan(s), ` +
        `left ${tooFresh} unreferenced file(s) under the 48h age rail`,
    );
  }

  /**
   * Every storage key any DB row still points at. These are the only columns
   * that hold upload keys (see the storage.ts doc comment): payment proofs,
   * ticket photos, user avatars and guest photos.
   */
  private async referencedKeys(): Promise<Set<string>> {
    const [proofs, ticketPhotos, avatars, guestPhotos] = await Promise.all([
      this.prisma.paymentSubmission.findMany({ select: { proofPath: true } }),
      this.prisma.ticketPhoto.findMany({ select: { path: true } }),
      this.prisma.user.findMany({
        where: { avatarPath: { not: null } },
        select: { avatarPath: true },
      }),
      this.prisma.guest.findMany({
        where: { photoPath: { not: null } },
        select: { photoPath: true },
      }),
    ]);
    return new Set<string>([
      ...proofs.map((p) => p.proofPath),
      ...ticketPhotos.map((p) => p.path),
      ...avatars.map((u) => u.avatarPath as string),
      ...guestPhotos.map((g) => g.photoPath as string),
    ]);
  }

  /** Recursively lists all regular files under `dir` (absolute paths). */
  private async listFiles(dir: string): Promise<string[]> {
    const entries = await readdir(dir, { withFileTypes: true });
    const files: string[] = [];
    for (const entry of entries) {
      const absolute = join(dir, entry.name);
      if (entry.isDirectory()) {
        files.push(...(await this.listFiles(absolute)));
      } else if (entry.isFile()) {
        files.push(absolute);
      }
    }
    return files;
  }
}
