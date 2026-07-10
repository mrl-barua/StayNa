import { mkdir, mkdtemp, rm, utimes, writeFile } from 'fs/promises';
import { existsSync } from 'fs';
import { tmpdir } from 'os';
import { join } from 'path';
import { UploadGcCron } from './upload-gc.cron';

const HOUR_MS = 60 * 60 * 1000;

/** Writes a file under the storage root and back-dates its mtime by `ageHours`. */
async function seedFile(root: string, key: string, ageHours: number) {
  const absolute = join(root, ...key.split('/'));
  await mkdir(join(absolute, '..'), { recursive: true });
  await writeFile(absolute, 'x');
  const then = new Date(Date.now() - ageHours * HOUR_MS);
  await utimes(absolute, then, then);
  return absolute;
}

function prismaWith(
  refs: {
    proofs?: string[];
    ticketPhotos?: string[];
    avatars?: string[];
    guests?: string[];
  } = {},
  opts: { lockAcquired?: boolean } = {},
) {
  return {
    $transaction: jest.fn(
      (cb: (tx: { $queryRaw: jest.Mock }) => Promise<unknown>) =>
        cb({
          $queryRaw: jest
            .fn()
            .mockResolvedValue([{ locked: opts.lockAcquired ?? true }]),
        }),
    ),
    paymentSubmission: {
      findMany: jest
        .fn()
        .mockResolvedValue((refs.proofs ?? []).map((proofPath) => ({ proofPath }))),
    },
    ticketPhoto: {
      findMany: jest
        .fn()
        .mockResolvedValue((refs.ticketPhotos ?? []).map((path) => ({ path }))),
    },
    user: {
      findMany: jest
        .fn()
        .mockResolvedValue((refs.avatars ?? []).map((avatarPath) => ({ avatarPath }))),
    },
    guest: {
      findMany: jest
        .fn()
        .mockResolvedValue((refs.guests ?? []).map((photoPath) => ({ photoPath }))),
    },
  };
}

function configWith(vars: Record<string, string | undefined>) {
  return { get: jest.fn((key: string) => vars[key]) };
}

describe('UploadGcCron.collect()', () => {
  let root: string;

  beforeEach(async () => {
    root = await mkdtemp(join(tmpdir(), 'upload-gc-'));
  });

  afterEach(async () => {
    await rm(root, { recursive: true, force: true });
  });

  it('S3 driver (UPLOAD_BUCKET set) → skips entirely: no lock, no queries', async () => {
    const prisma = prismaWith();
    const cron = new UploadGcCron(
      prisma as any,
      configWith({ UPLOAD_BUCKET: 'my-bucket', UPLOAD_DIR: root }) as any,
    );

    await cron.collect();

    expect(prisma.$transaction).not.toHaveBeenCalled();
    expect(prisma.paymentSubmission.findMany).not.toHaveBeenCalled();
  });

  it('advisory lock held elsewhere → scans nothing, deletes nothing', async () => {
    const orphan = await seedFile(root, 'proofs/orphan.jpg', 72);
    const prisma = prismaWith({}, { lockAcquired: false });
    const cron = new UploadGcCron(
      prisma as any,
      configWith({ UPLOAD_DIR: root }) as any,
    );

    await cron.collect();

    expect(prisma.paymentSubmission.findMany).not.toHaveBeenCalled();
    expect(existsSync(orphan)).toBe(true);
  });

  it('deletes only unreferenced files older than 48h; keeps referenced and fresh ones', async () => {
    const oldOrphan = await seedFile(root, 'proofs/old-orphan.jpg', 72);
    const nestedOrphan = await seedFile(root, 'tickets/deep/old-orphan.png', 72);
    const freshOrphan = await seedFile(root, 'avatars/fresh-orphan.jpg', 1);
    const referencedProof = await seedFile(root, 'proofs/kept.jpg', 72);
    const referencedTicket = await seedFile(root, 'tickets/kept.jpg', 72);
    const referencedAvatar = await seedFile(root, 'avatars/kept.jpg', 72);
    const referencedGuest = await seedFile(root, 'guests/kept.jpg', 72);

    const prisma = prismaWith({
      proofs: ['proofs/kept.jpg'],
      ticketPhotos: ['tickets/kept.jpg'],
      avatars: ['avatars/kept.jpg'],
      guests: ['guests/kept.jpg'],
    });
    const cron = new UploadGcCron(
      prisma as any,
      configWith({ UPLOAD_DIR: root }) as any,
    );

    await cron.collect();

    // Orphans past the age rail are gone — including in nested subdirectories.
    expect(existsSync(oldOrphan)).toBe(false);
    expect(existsSync(nestedOrphan)).toBe(false);
    // The 48h rail protects possibly-mid-upload files.
    expect(existsSync(freshOrphan)).toBe(true);
    // Every DB-referenced file survives regardless of age.
    expect(existsSync(referencedProof)).toBe(true);
    expect(existsSync(referencedTicket)).toBe(true);
    expect(existsSync(referencedAvatar)).toBe(true);
    expect(existsSync(referencedGuest)).toBe(true);
  });

  it('missing storage root → logs and returns without querying references', async () => {
    const prisma = prismaWith();
    const cron = new UploadGcCron(
      prisma as any,
      configWith({ UPLOAD_DIR: join(root, 'does-not-exist') }) as any,
    );

    await expect(cron.collect()).resolves.toBeUndefined();
    expect(prisma.paymentSubmission.findMany).not.toHaveBeenCalled();
  });

  it('only queries avatar/guest rows that actually hold a path (not-null filter)', async () => {
    const prisma = prismaWith();
    const cron = new UploadGcCron(
      prisma as any,
      configWith({ UPLOAD_DIR: root }) as any,
    );

    await cron.collect();

    expect(prisma.user.findMany).toHaveBeenCalledWith({
      where: { avatarPath: { not: null } },
      select: { avatarPath: true },
    });
    expect(prisma.guest.findMany).toHaveBeenCalledWith({
      where: { photoPath: { not: null } },
      select: { photoPath: true },
    });
  });
});
