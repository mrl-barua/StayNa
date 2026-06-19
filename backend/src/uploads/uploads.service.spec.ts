import { UnsupportedMediaTypeException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { access, mkdtemp } from 'fs/promises';
import { tmpdir } from 'os';
import { join } from 'path';
import { Readable } from 'stream';
import { UploadsService } from './uploads.service';

const drain = async (stream: Readable): Promise<Buffer> => {
  const chunks: Buffer[] = [];
  for await (const chunk of stream) chunks.push(Buffer.from(chunk as Buffer));
  return Buffer.concat(chunks);
};

const file = (mimetype: string, body = 'img'): Express.Multer.File =>
  ({ buffer: Buffer.from(body), mimetype }) as Express.Multer.File;

describe('UploadsService (LocalDisk)', () => {
  let root: string;
  let svc: UploadsService;

  beforeEach(async () => {
    // No UPLOAD_BUCKET → LocalDiskStorageDriver rooted at a fresh tmpdir.
    root = await mkdtemp(join(tmpdir(), 'stayna-uploads-svc-'));
    const config = {
      get: (key: string) => (key === 'UPLOAD_DIR' ? root : undefined),
    } as unknown as ConfigService;
    svc = new UploadsService(config);
  });

  describe('saveImage()', () => {
    it('rejects an unsupported mime type', async () => {
      await expect(svc.saveImage(file('application/pdf'), 'tickets')).rejects.toBeInstanceOf(
        UnsupportedMediaTypeException,
      );
    });

    it.each([
      ['image/jpeg', 'jpg'],
      ['image/png', 'png'],
      ['image/webp', 'webp'],
    ])('stores a %s as subdir/<uuid>.%s and writes the file', async (mime, ext) => {
      const key = await svc.saveImage(file(mime), 'tickets');

      const re = new RegExp(
        `^tickets/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\\.${ext}$`,
      );
      expect(key).toMatch(re);
      // The file actually landed on disk under the tmpdir root.
      await expect(access(join(root, key))).resolves.toBeUndefined();
    });
  });

  describe('contentType()', () => {
    it('maps known extensions to their image mime type', () => {
      expect(svc.contentType('proofs/a.jpg')).toBe('image/jpeg');
      expect(svc.contentType('proofs/a.png')).toBe('image/png');
      expect(svc.contentType('proofs/a.webp')).toBe('image/webp');
    });

    it('is case-insensitive on the extension', () => {
      expect(svc.contentType('proofs/a.JPG')).toBe('image/jpeg');
    });

    it('falls back to application/octet-stream for unknown extensions', () => {
      expect(svc.contentType('proofs/a.gif')).toBe('application/octet-stream');
    });
  });

  describe('getStream()', () => {
    it('round-trips a saved image', async () => {
      const key = await svc.saveImage(file('image/jpeg', 'roundtrip'), 'proofs');

      expect(await drain(await svc.getStream(key))).toEqual(
        Buffer.from('roundtrip'),
      );
    });
  });
});
