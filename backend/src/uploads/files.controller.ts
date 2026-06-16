import {
  Controller,
  Get,
  NotFoundException,
  Param,
  StreamableFile,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { createReadStream, existsSync } from 'fs';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from './uploads.service';

const SAFE_FILENAME = /^[A-Za-z0-9-]+\.(jpg|png|webp)$/;

/**
 * Serves uploaded images behind auth (DESIGN.md: proofs are private).
 * Access is granted only if the requester is linked to the DB record
 * that references the file.
 */
@ApiTags('files')
@ApiBearerAuth()
@Controller('files')
export class FilesController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly uploads: UploadsService,
  ) {}

  @Get('proofs/:filename')
  @ApiOperation({ summary: 'Payment proof image (bill tenant or house owner)' })
  async proof(
    @CurrentUser() user: AuthUser,
    @Param('filename') filename: string,
  ): Promise<StreamableFile> {
    if (!SAFE_FILENAME.test(filename)) {
      throw new NotFoundException('File not found');
    }
    const proofPath = `proofs/${filename}`;
    const submission = await this.prisma.paymentSubmission.findFirst({
      where: {
        proofPath,
        bill: {
          tenancy:
            user.role === Role.OWNER
              ? { room: { house: { ownerId: user.id } } }
              : { userId: user.id },
        },
      },
      select: { id: true },
    });
    if (!submission) throw new NotFoundException('File not found');
    return this.stream(proofPath);
  }

  @Get('tickets/:filename')
  @ApiOperation({ summary: 'Ticket photo (filing tenant or house owner)' })
  async ticketPhoto(
    @CurrentUser() user: AuthUser,
    @Param('filename') filename: string,
  ): Promise<StreamableFile> {
    if (!SAFE_FILENAME.test(filename)) {
      throw new NotFoundException('File not found');
    }
    const photoPath = `tickets/${filename}`;
    const photo = await this.prisma.ticketPhoto.findFirst({
      where: {
        path: photoPath,
        ticket: {
          tenancy:
            user.role === Role.OWNER
              ? { room: { house: { ownerId: user.id } } }
              : { userId: user.id },
        },
      },
      select: { id: true },
    });
    if (!photo) throw new NotFoundException('File not found');
    return this.stream(photoPath);
  }

  @Get('guests/:filename')
  @ApiOperation({ summary: 'Guest photo (tenancy host tenant or house owner)' })
  async guestPhoto(
    @CurrentUser() user: AuthUser,
    @Param('filename') filename: string,
  ): Promise<StreamableFile> {
    if (!SAFE_FILENAME.test(filename)) {
      throw new NotFoundException('File not found');
    }
    const photoPath = `guests/${filename}`;
    const guest = await this.prisma.guest.findFirst({
      where: {
        photoPath,
        tenancy:
          user.role === Role.OWNER
            ? { room: { house: { ownerId: user.id } } }
            : { userId: user.id },
      },
      select: { id: true },
    });
    if (!guest) throw new NotFoundException('File not found');
    return this.stream(photoPath);
  }

  @Get('avatars/:filename')
  @ApiOperation({ summary: 'Profile avatar (self, or your tenants if owner)' })
  async avatar(
    @CurrentUser() user: AuthUser,
    @Param('filename') filename: string,
  ): Promise<StreamableFile> {
    if (!SAFE_FILENAME.test(filename)) {
      throw new NotFoundException('File not found');
    }
    const avatarPath = `avatars/${filename}`;
    // ADMIN sees any avatar. Otherwise: own avatar, or any of the requester's
    // tenants' avatars (the tenancies-ownerId branch can't match for a tenant).
    const owner = await this.prisma.user.findFirst({
      where:
        user.role === Role.ADMIN
          ? { avatarPath }
          : {
              avatarPath,
              OR: [
                { id: user.id },
                {
                  tenancies: {
                    some: { room: { house: { ownerId: user.id } } },
                  },
                },
              ],
            },
      select: { id: true },
    });
    if (!owner) throw new NotFoundException('File not found');
    return this.stream(avatarPath);
  }

  private stream(relativePath: string): StreamableFile {
    const absolute = this.uploads.absolutePath(relativePath);
    if (!existsSync(absolute)) throw new NotFoundException('File not found');
    return new StreamableFile(createReadStream(absolute), {
      type: this.uploads.contentType(relativePath),
      disposition: 'inline',
    });
  }
}
