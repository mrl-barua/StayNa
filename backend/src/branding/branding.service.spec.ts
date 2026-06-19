import { Test, TestingModule } from '@nestjs/testing';
import { BrandPreset } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { BrandingService } from './branding.service';

const OWNER_ID = 'owner-uuid';

async function buildService(prismaMock: object): Promise<BrandingService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      BrandingService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<BrandingService>(BrandingService);
}

describe('BrandingService.getForOwner()', () => {
  it('returns defaults (DEFAULT preset, null accent) when no row exists', async () => {
    const prisma = {
      ownerBranding: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma);

    const result = await svc.getForOwner(OWNER_ID);

    expect(prisma.ownerBranding.findUnique).toHaveBeenCalledWith({
      where: { ownerId: OWNER_ID },
    });
    expect(result).toEqual({ preset: BrandPreset.DEFAULT, accent: null });
  });

  it('maps a stored row to preset + accent', async () => {
    const prisma = {
      ownerBranding: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ preset: BrandPreset.JAPANESE, accentHex: '#BC002D' }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.getForOwner(OWNER_ID);

    expect(result).toEqual({ preset: BrandPreset.JAPANESE, accent: '#BC002D' });
  });
});

describe('BrandingService.upsertForOwner()', () => {
  it('upserts with the supplied accent and returns the mapped dto', async () => {
    const prisma = {
      ownerBranding: {
        upsert: jest
          .fn()
          .mockResolvedValue({ preset: BrandPreset.FOREST, accentHex: '#0B6E4F' }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.upsertForOwner(OWNER_ID, {
      preset: BrandPreset.FOREST,
      accentHex: '#0B6E4F',
    });

    expect(prisma.ownerBranding.upsert).toHaveBeenCalledWith({
      where: { ownerId: OWNER_ID },
      create: {
        ownerId: OWNER_ID,
        preset: BrandPreset.FOREST,
        accentHex: '#0B6E4F',
      },
      update: { preset: BrandPreset.FOREST, accentHex: '#0B6E4F' },
    });
    expect(result).toEqual({ preset: BrandPreset.FOREST, accent: '#0B6E4F' });
  });

  it('coerces a missing accent to null in both create and update', async () => {
    const prisma = {
      ownerBranding: {
        upsert: jest
          .fn()
          .mockResolvedValue({ preset: BrandPreset.SUNSET, accentHex: null }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.upsertForOwner(OWNER_ID, {
      preset: BrandPreset.SUNSET,
    });

    const arg = prisma.ownerBranding.upsert.mock.calls[0][0];
    expect(arg.create.accentHex).toBeNull();
    expect(arg.update.accentHex).toBeNull();
    expect(result).toEqual({ preset: BrandPreset.SUNSET, accent: null });
  });
});

describe('BrandingService.resolveForOwner()', () => {
  it('delegates to getForOwner', async () => {
    const prisma = {
      ownerBranding: {
        findUnique: jest
          .fn()
          .mockResolvedValue({ preset: BrandPreset.JAPANESE, accentHex: null }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.resolveForOwner(OWNER_ID);

    expect(prisma.ownerBranding.findUnique).toHaveBeenCalledWith({
      where: { ownerId: OWNER_ID },
    });
    expect(result).toEqual({ preset: BrandPreset.JAPANESE, accent: null });
  });
});
