import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Role } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { PrismaService } from '../prisma/prisma.service';
import { CreateOwnerDto } from './dto/admin.dto';
import { generateTempPassword } from './password.util';

const OWNER_SELECT = {
  id: true,
  name: true,
  email: true,
  phone: true,
  active: true,
  createdAt: true,
  _count: { select: { houses: true } },
} as const;

@Injectable()
export class AdminService {
  constructor(private readonly prisma: PrismaService) {}

  /**
   * Create an owner with a generated temporary password. The plaintext is
   * returned ONCE (only here) for the admin to hand over; only the hash is
   * stored.
   */
  async createOwner(dto: CreateOwnerDto) {
    const email = dto.email.toLowerCase();
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException('Email is already registered');

    const temporaryPassword = generateTempPassword();
    const owner = await this.prisma.user.create({
      data: {
        role: Role.OWNER,
        email,
        name: dto.name,
        phone: dto.phone,
        passwordHash: await bcrypt.hash(temporaryPassword, 10),
      },
      select: OWNER_SELECT,
    });
    return { owner, temporaryPassword };
  }

  /** All owners, newest first, with their boarding-house count. */
  listOwners() {
    return this.prisma.user.findMany({
      where: { role: Role.OWNER },
      orderBy: { createdAt: 'desc' },
      select: OWNER_SELECT,
    });
  }

  /** Re-roll an owner's password; returns the new plaintext once. */
  async resetPassword(ownerId: string) {
    const owner = await this.requireOwner(ownerId);
    const temporaryPassword = generateTempPassword();
    await this.prisma.user.update({
      where: { id: owner.id },
      data: { passwordHash: await bcrypt.hash(temporaryPassword, 10) },
    });
    // Invalidate existing sessions so the old password truly stops working.
    await this.prisma.refreshToken.deleteMany({ where: { userId: owner.id } });
    return { ownerId: owner.id, temporaryPassword };
  }

  /** Suspend or re-enable an owner. Suspending also kills active sessions. */
  async setActive(ownerId: string, active: boolean) {
    await this.requireOwner(ownerId);
    const owner = await this.prisma.user.update({
      where: { id: ownerId },
      data: { active },
      select: OWNER_SELECT,
    });
    if (!active) {
      await this.prisma.refreshToken.deleteMany({ where: { userId: ownerId } });
    }
    return owner;
  }

  private async requireOwner(ownerId: string) {
    const owner = await this.prisma.user.findFirst({
      where: { id: ownerId, role: Role.OWNER },
      select: { id: true },
    });
    if (!owner) throw new NotFoundException('Owner not found');
    return owner;
  }
}
