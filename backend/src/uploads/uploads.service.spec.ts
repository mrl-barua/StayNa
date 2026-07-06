import {
  BadRequestException,
  UnsupportedMediaTypeException,
} from '@nestjs/common';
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

// Tiny fixtures carrying each format's real magic bytes plus a trailer, so a
// "file" both passes signature validation and has recognizable content.
const MAGIC: Record<string, Buffer> = {
  'image/jpeg': Buffer.from([0xff, 0xd8, 0xff, 0xe0]),
  'image/png': Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  'image/webp': Buffer.concat([
    Buffer.from('RIFF'),
    Buffer.from([0x24, 0x00, 0x00, 0x00]), // little-endian chunk size (don't care)
    Buffer.from('WEBP'),
  ]),
};

const imageBytes = (mimetype: string, trailer = 'img'): Buffer =>
  Buffer.concat([MAGIC[mimetype], Buffer.from(trailer)]);

const file = (mimetype: string, buffer: Buffer): Express.Multer.File =>
  ({ buffer, mimetype }) as Express.Multer.File;

const image = (mimetype: string, trailer = 'img'): Express.Multer.File =>
  file(mimetype, imageBytes(mimetype, trailer));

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
      await expect(
        svc.saveImage(
          file('application/pdf', Buffer.from('%PDF-1.7')),
          'tickets',
        ),
      ).rejects.toBeInstanceOf(UnsupportedMediaTypeException);
    });

    it.each([
      ['image/jpeg', 'jpg'],
      ['image/png', 'png'],
      ['image/webp', 'webp'],
    ])(
      'stores a %s as subdir/<uuid>.%s and writes the file',
      async (mime, ext) => {
        const key = await svc.saveImage(image(mime), 'tickets');

        const re = new RegExp(
          `^tickets/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\\.${ext}$`,
        );
        expect(key).toMatch(re);
        // The file actually landed on disk under the tmpdir root.
        await expect(access(join(root, key))).resolves.toBeUndefined();
      },
    );

    describe('magic-byte validation (the declared Content-Type is attacker-controlled)', () => {
      it.each([['image/jpeg'], ['image/png'], ['image/webp']])(
        '400s when the bytes are not really a %s',
        async (mime) => {
          // A plausible-looking non-image payload smuggled under an image mime.
          const payload = Buffer.from('<svg onload=alert(1)></svg>');
          await expect(
            svc.saveImage(file(mime, payload), 'tickets'),
          ).rejects.toBeInstanceOf(BadRequestException);
        },
      );

      it('400s on a cross-format mismatch (PNG bytes declared as JPEG)', async () => {
        await expect(
          svc.saveImage(file('image/jpeg', imageBytes('image/png')), 'tickets'),
        ).rejects.toBeInstanceOf(BadRequestException);
      });

      it('400s on a truncated signature (empty and 2-byte buffers)', async () => {
        await expect(
          svc.saveImage(file('image/jpeg', Buffer.alloc(0)), 'tickets'),
        ).rejects.toBeInstanceOf(BadRequestException);
        await expect(
          svc.saveImage(
            file('image/jpeg', Buffer.from([0xff, 0xd8])),
            'tickets',
          ),
        ).rejects.toBeInstanceOf(BadRequestException);
      });

      it('400s on a WEBP with a RIFF header but the wrong form type', async () => {
        const wav = Buffer.concat([
          Buffer.from('RIFF'),
          Buffer.from([0x24, 0x00, 0x00, 0x00]),
          Buffer.from('WAVE'),
        ]);
        await expect(
          svc.saveImage(file('image/webp', wav), 'tickets'),
        ).rejects.toBeInstanceOf(BadRequestException);
      });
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
      const bytes = imageBytes('image/jpeg', 'roundtrip');
      const key = await svc.saveImage(file('image/jpeg', bytes), 'proofs');

      expect(await drain(await svc.getStream(key))).toEqual(bytes);
    });
  });
});
