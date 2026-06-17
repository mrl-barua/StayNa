import { Injectable } from '@nestjs/common';
import { BrandPreset } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { UpdateBrandingDto } from './dto/branding.dto';

export interface BrandingDto {
  preset: BrandPreset;
  /** #RRGGBB, or null to use the preset's own accent. */
  accent: string | null;
}

@Injectable()
export class BrandingService {
  constructor(private readonly prisma: PrismaService) {}

  /** The owner's brand, or defaults if they have never customized. */
  async getForOwner(ownerId: string): Promise<BrandingDto> {
    const row = await this.prisma.ownerBranding.findUnique({
      where: { ownerId },
    });
    return this.toDto(row);
  }

  /** Create or replace the owner's brand (PUT is a full replace). */
  async upsertForOwner(
    ownerId: string,
    dto: UpdateBrandingDto,
  ): Promise<BrandingDto> {
    const accentHex = dto.accentHex ?? null;
    const row = await this.prisma.ownerBranding.upsert({
      where: { ownerId },
      create: { ownerId, preset: dto.preset, accentHex },
      update: { preset: dto.preset, accentHex },
    });
    return this.toDto(row);
  }

  /**
   * Resolve a brand for propagation to a tenant. Same result as getForOwner,
   * named separately because the caller passes the *owner's* id (resolved from
   * the tenant's house), not the authenticated user's.
   */
  resolveForOwner(ownerId: string): Promise<BrandingDto> {
    return this.getForOwner(ownerId);
  }

  private toDto(
    row: { preset: BrandPreset; accentHex: string | null } | null,
  ): BrandingDto {
    return {
      preset: row?.preset ?? BrandPreset.DEFAULT,
      accent: row?.accentHex ?? null,
    };
  }
}
