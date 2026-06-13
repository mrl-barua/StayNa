import {
  Injectable,
  NotFoundException,
  UnsupportedMediaTypeException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'crypto';
import { mkdir, writeFile } from 'fs/promises';
import { join, resolve, sep } from 'path';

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
  private readonly root: string;

  constructor(config: ConfigService) {
    this.root = resolve(config.get<string>('UPLOAD_DIR') ?? './uploads');
  }

  /** Stores an uploaded image and returns its relative path, e.g. "proofs/<uuid>.jpg". */
  async saveImage(file: Express.Multer.File, subdir: string): Promise<string> {
    const extension = EXTENSION_BY_MIME[file.mimetype];
    if (!extension) {
      throw new UnsupportedMediaTypeException(
        'Only JPEG, PNG or WebP images are accepted',
      );
    }
    const filename = `${randomUUID()}.${extension}`;
    await mkdir(join(this.root, subdir), { recursive: true });
    await writeFile(join(this.root, subdir, filename), file.buffer);
    return `${subdir}/${filename}`;
  }

  /** Resolves a stored relative path, refusing anything outside the upload root. */
  absolutePath(relativePath: string): string {
    const absolute = resolve(this.root, relativePath);
    if (!absolute.startsWith(this.root + sep)) {
      throw new NotFoundException('File not found');
    }
    return absolute;
  }

  contentType(path: string): string {
    const extension = path.slice(path.lastIndexOf('.') + 1).toLowerCase();
    return MIME_BY_EXTENSION[extension] ?? 'application/octet-stream';
  }
}
