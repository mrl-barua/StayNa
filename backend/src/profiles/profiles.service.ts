import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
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
    const avatarPath = photo
      ? await this.uploads.saveImage(photo, 'avatars')
      : undefined;

    // Prisma ignores `undefined`, so omitted fields are left untouched.
    return this.prisma.user.update({
      where: { id: userId },
      data: {
        name: dto.name,
        phone: dto.phone,
        avatarPath,
      },
      select: PROFILE_SELECT,
    });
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
      select: { userId: true },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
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
