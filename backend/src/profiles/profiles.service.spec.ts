import {
  BadRequestException,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import { ProfilesService } from './profiles.service';

const USER_ID = 'user-uuid';
const OWNER_ID = 'owner-uuid';
const TENANCY_ID = 'tenancy-uuid';
const TENANT_USER_ID = 'tenant-user-uuid';

async function buildService(
  prismaMock: object,
  uploadsMock: object,
): Promise<ProfilesService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      ProfilesService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: UploadsService, useValue: uploadsMock },
    ],
  }).compile();
  return module.get<ProfilesService>(ProfilesService);
}

describe('ProfilesService.updateOwnProfile', () => {
  it('updates name and phone', async () => {
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = { user: { update } };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await svc.updateOwnProfile(USER_ID, { name: 'Maria', phone: '0917' });

    const data = update.mock.calls[0][0].data;
    expect(data.name).toBe('Maria');
    expect(data.phone).toBe('0917');
    expect(uploads.saveImage).not.toHaveBeenCalled();
  });

  it('saves the photo to "avatars" and sets avatarPath when a photo is given', async () => {
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = {
      user: {
        findUnique: jest.fn().mockResolvedValue({ avatarPath: null }),
        update,
      },
    };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('avatars/pic.jpg'),
      deleteImage: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, uploads);

    const photo = { mimetype: 'image/jpeg' } as Express.Multer.File;
    await svc.updateOwnProfile(USER_ID, {}, photo);

    expect(uploads.saveImage).toHaveBeenCalledWith(photo, 'avatars');
    expect(update.mock.calls[0][0].data.avatarPath).toBe('avatars/pic.jpg');
    // First avatar ever — there is no old blob to reclaim.
    expect(uploads.deleteImage).not.toHaveBeenCalled();
  });

  it('replacing an avatar deletes the old blob AFTER the DB update succeeds', async () => {
    const callOrder: string[] = [];
    const update = jest.fn().mockImplementation(() => {
      callOrder.push('db-update');
      return Promise.resolve({ id: USER_ID });
    });
    const prisma = {
      user: {
        findUnique: jest.fn().mockResolvedValue({ avatarPath: 'avatars/old.jpg' }),
        update,
      },
    };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('avatars/new.jpg'),
      deleteImage: jest.fn().mockImplementation(() => {
        callOrder.push('delete-old');
        return Promise.resolve();
      }),
    };
    const svc = await buildService(prisma, uploads);

    const photo = { mimetype: 'image/jpeg' } as Express.Multer.File;
    await svc.updateOwnProfile(USER_ID, {}, photo);

    expect(uploads.deleteImage).toHaveBeenCalledWith('avatars/old.jpg');
    // The old blob must only go once the DB points at the new one.
    expect(callOrder).toEqual(['db-update', 'delete-old']);
  });

  it('reclaims the NEW blob (not the old one) when the DB update fails', async () => {
    const dbError = new Error('db down');
    const prisma = {
      user: {
        findUnique: jest.fn().mockResolvedValue({ avatarPath: 'avatars/old.jpg' }),
        update: jest.fn().mockRejectedValue(dbError),
      },
    };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('avatars/new.jpg'),
      deleteImage: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, uploads);

    const photo = { mimetype: 'image/jpeg' } as Express.Multer.File;
    await expect(svc.updateOwnProfile(USER_ID, {}, photo)).rejects.toThrow(
      dbError,
    );
    expect(uploads.deleteImage).toHaveBeenCalledWith('avatars/new.jpg');
    expect(uploads.deleteImage).not.toHaveBeenCalledWith('avatars/old.jpg');
  });

  it('no photo → no avatar lookup and no blob deletion', async () => {
    const findUnique = jest.fn();
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = { user: { findUnique, update } };
    const uploads = { saveImage: jest.fn(), deleteImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await svc.updateOwnProfile(USER_ID, { name: 'Maria' });

    expect(findUnique).not.toHaveBeenCalled();
    expect(uploads.deleteImage).not.toHaveBeenCalled();
  });

  it('never includes email in the prisma update payload', async () => {
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = { user: { update } };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await svc.updateOwnProfile(USER_ID, { name: 'Maria', phone: '0917' });

    const data = update.mock.calls[0][0].data;
    expect(data).not.toHaveProperty('email');
    expect(data).not.toHaveProperty('role');
    expect(data).not.toHaveProperty('permanentAddress');
    expect(data).not.toHaveProperty('idNumber');
  });

  it('leaves omitted fields as undefined (Prisma skips them) and never forces avatarPath', async () => {
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = { user: { update } };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await svc.updateOwnProfile(USER_ID, { name: 'Maria' });

    const data = update.mock.calls[0][0].data;
    expect(data.name).toBe('Maria');
    expect(data.phone).toBeUndefined();
    // No photo → avatarPath must stay undefined, not null (never clears it).
    expect(data.avatarPath).toBeUndefined();
  });
});

describe('ProfilesService.updateTenantProfile', () => {
  it('updates address/idType/idNumber for an owned, registered tenancy', async () => {
    const update = jest.fn().mockResolvedValue({ id: TENANT_USER_ID });
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ userId: TENANT_USER_ID, status: 'ACTIVE' }),
      },
      user: { update },
    };
    const svc = await buildService(prisma, {});

    await svc.updateTenantProfile(OWNER_ID, TENANCY_ID, {
      permanentAddress: '123 Mabini St',
      idType: 'Drivers License',
      idNumber: 'N01-23-456789',
    });

    expect(prisma.tenancy.findFirst).toHaveBeenCalledWith({
      where: { id: TENANCY_ID, room: { house: { ownerId: OWNER_ID } } },
      select: { userId: true, status: true },
    });
    const call = update.mock.calls[0][0];
    expect(call.where).toEqual({ id: TENANT_USER_ID });
    expect(call.data.permanentAddress).toBe('123 Mabini St');
    expect(call.data.idType).toBe('Drivers License');
    expect(call.data.idNumber).toBe('N01-23-456789');
    // Self-only fields are never touched here.
    expect(call.data).not.toHaveProperty('name');
    expect(call.data).not.toHaveProperty('phone');
    expect(call.data).not.toHaveProperty('email');
    expect(call.data).not.toHaveProperty('avatarPath');
  });

  it('throws NotFound when the tenancy is not the owner’s', async () => {
    const update = jest.fn();
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(null) },
      user: { update },
    };
    const svc = await buildService(prisma, {});

    await expect(
      svc.updateTenantProfile(OWNER_ID, TENANCY_ID, { idNumber: 'X' }),
    ).rejects.toThrow(NotFoundException);
    expect(update).not.toHaveBeenCalled();
  });

  it('throws BadRequest when the tenant has not registered (userId is null)', async () => {
    const update = jest.fn();
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ userId: null, status: 'ACTIVE' }),
      },
      user: { update },
    };
    const svc = await buildService(prisma, {});

    await expect(
      svc.updateTenantProfile(OWNER_ID, TENANCY_ID, { idNumber: 'X' }),
    ).rejects.toThrow(BadRequestException);
    expect(update).not.toHaveBeenCalled();
  });

  it('ARCHIVED tenancy → 409; the ex-landlord can no longer touch (or read back) gov-ID/address', async () => {
    const update = jest.fn();
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ userId: TENANT_USER_ID, status: 'ARCHIVED' }),
      },
      user: { update },
    };
    const svc = await buildService(prisma, {});

    await expect(
      svc.updateTenantProfile(OWNER_ID, TENANCY_ID, { idNumber: 'X' }),
    ).rejects.toThrow(ConflictException);
    expect(update).not.toHaveBeenCalled();
  });
});

describe('auth.me select shape (profile fields)', () => {
  // Guards the privacy contract: the self-view select must expose the profile
  // fields so the boarder can see their own avatar/address/ID.
  it('PROFILE_SELECT-equivalent fields are returned by updateOwnProfile select', async () => {
    const update = jest.fn().mockResolvedValue({ id: USER_ID });
    const prisma = { user: { update } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.updateOwnProfile(USER_ID, { name: 'Maria' });

    const select = update.mock.calls[0][0].select;
    expect(select).toMatchObject({
      id: true,
      role: true,
      email: true,
      name: true,
      phone: true,
      avatarPath: true,
      permanentAddress: true,
      idType: true,
      idNumber: true,
    });
  });
});
