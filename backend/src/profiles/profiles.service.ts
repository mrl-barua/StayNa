import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { TenancyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import {
  UpdateOwnProfileDto,
  UpdateTenantProfileDto,
} from './dto/profiles.dto';

// Same shape as auth.me — a user seeing their OWN address/ID is fine.
const PROFILE_SELECT = {
  id: true,
  role: true,
  email: true,
  name: true,
  phone: true,
  avatarPath: true,
  permanentAddress: true,
  idType: true,
  idNumber: true,
} as const;

@Injectable()
export class ProfilesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly uploads: UploadsService,
  ) {}

  /**
   * Self-service edit (owner or tenant): photo, name, phone ONLY.
   * Never touches email, role, or the owner-managed fields.
   */
  async updateOwnProfile(
    userId: string,
    dto: UpdateOwnProfileDto,
    photo?: Express.Multer.File,
  ) {
    // When replacing the avatar, remember the old blob so it can be reclaimed
    // once the DB points at the new one (otherwise it is orphaned forever).
    let previousAvatarPath: string | null = null;
    if (photo) {
      const existing = await this.prisma.user.findUnique({
        where: { id: userId },
        select: { avatarPath: true },
      });
      previousAvatarPath = existing?.avatarPath ?? null;
    }

    const avatarPath = photo
      ? await this.uploads.saveImage(photo, 'avatars')
      : undefined;

    let updated;
    try {
      // Prisma ignores `undefined`, so omitted fields are left untouched.
      updated = await this.prisma.user.update({
        where: { id: userId },
        data: {
          name: dto.name,
          phone: dto.phone,
          avatarPath,
        },
        select: PROFILE_SELECT,
      });
    } catch (e) {
      // The DB never pointed at the new blob — reclaim it (best-effort).
      if (avatarPath) await this.uploads.deleteImage(avatarPath);
      throw e;
    }

    // New avatar is live — drop the replaced blob (best-effort, logged only).
    if (avatarPath && previousAvatarPath && previousAvatarPath !== avatarPath) {
      await this.uploads.deleteImage(previousAvatarPath);
    }
    return updated;
  }

  /**
   * Owner-managed fields for one of the owner's tenants (permanent address,
   * ID type/number — collected on paper). The owner can SEE these in the
   * tenancy detail view; they are never exposed to other tenants.
   */
  async updateTenantProfile(
    ownerId: string,
    tenancyId: string,
    dto: UpdateTenantProfileDto,
  ) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      select: { userId: true, status: true },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    // Gov-ID/address access is scoped to the CURRENT tenancy (same rule as
    // tenancies.detail): an ex-landlord must not edit — or read back via the
    // update response — a former tenant's sensitive identity fields.
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException(
        "Archived tenancies cannot be edited — the tenant's identity fields are no longer accessible",
      );
    }
    if (!tenancy.userId) {
      throw new BadRequestException(
        'This tenant has not registered an account yet',
      );
    }

    return this.prisma.user.update({
      where: { id: tenancy.userId },
      data: {
        permanentAddress: dto.permanentAddress,
        idType: dto.idType,
        idNumber: dto.idNumber,
      },
      select: PROFILE_SELECT,
    });
  }
}
