import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma, TenancyStatus } from '@prisma/client';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { UploadsService } from '../uploads/uploads.service';
import { CreateGuestDto, UpdateGuestDto } from './dto/guests.dto';
import { countRoomOccupants } from '../common/room-occupancy';
import { runSerializable } from '../common/serializable-transaction';

@Injectable()
export class GuestsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
    private readonly uploads: UploadsService,
    private readonly notifications: NotificationsService,
  ) {}

  /**
   * Adds a guest to a tenancy. The fee is snapshotted at add-time from the
   * provided amount, falling back to the room's rate, then the house default.
   * Guests count toward the room's capacity.
   */
  async add(
    ownerId: string,
    tenancyId: string,
    dto: CreateGuestDto,
    photo?: Express.Multer.File,
  ) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      select: {
        id: true,
        status: true,
        roomId: true,
        userId: true,
        room: {
          select: {
            capacity: true,
            guestFee: true,
            house: { select: { defaultGuestFee: true } },
          },
        },
      },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException('Archived tenancies cannot receive guests');
    }
    await this.subscription.assertRoomUnlocked(tenancy.roomId);

    // Fee snapshot: explicit override → per-room rate → house default.
    const resolvedFee =
      dto.feeAmount ??
      tenancy.room.guestFee?.toNumber() ??
      tenancy.room.house.defaultGuestFee?.toNumber();
    if (resolvedFee == null) {
      throw new BadRequestException(
        'No guest fee is set for this room or house. Set a guest fee or provide one when adding the guest.',
      );
    }

    const photoPath = photo
      ? await this.uploads.saveImage(photo, 'guests')
      : null;

    // SERIALIZABLE so two concurrent adds can't both pass the capacity check;
    // the losing transaction retries once, then 409s.
    const guest = await runSerializable(
      this.prisma,
      async (tx) => {
        const occupants = await countRoomOccupants(tx, tenancy.roomId);
        if (occupants >= tenancy.room.capacity) {
          throw new ConflictException(
            `Room is full (${occupants}/${tenancy.room.capacity} slots taken)`,
          );
        }

        return tx.guest.create({
          data: {
            tenancyId,
            name: dto.name,
            feeAmount: new Prisma.Decimal(resolvedFee),
            photoPath,
          },
        });
      },
      'Another update filled this room at the same time — please try again.',
    );

    if (tenancy.userId) {
      await this.notifications.create({
        userId: tenancy.userId,
        type: NotificationType.GUEST_ADDED,
        title: 'Guest added',
        body: `${dto.name} was added to your room — a ₱${resolvedFee} monthly guest fee will appear on your bill.`,
        payload: { tenancyId, guestId: guest.id },
      });
    }
    return guest;
  }

  /** Active guests on a tenancy (owner view). */
  async listForTenancy(ownerId: string, tenancyId: string) {
    await this.assertTenancyOwned(ownerId, tenancyId);
    return this.prisma.guest.findMany({
      where: { tenancyId, removedAt: null },
      orderBy: { addedAt: 'asc' },
    });
  }

  /**
   * Editing here is the ONLY way a guest's fee snapshot changes — later rate
   * changes on the room/house do not retroactively touch existing guests.
   */
  async update(ownerId: string, guestId: string, dto: UpdateGuestDto) {
    const guest = await this.assertOwned(ownerId, guestId);
    await this.subscription.assertRoomUnlocked(guest.tenancy.roomId);
    return this.prisma.guest.update({
      where: { id: guestId },
      data: {
        name: dto.name,
        feeAmount:
          dto.feeAmount !== undefined
            ? new Prisma.Decimal(dto.feeAmount)
            : undefined,
      },
    });
  }

  /**
   * Soft-removes a guest (frees the slot, stops the charge). Idempotent.
   * NOT lock-guarded — reducing usage must stay allowed even when locked,
   * consistent with move-out/archive being exempt.
   */
  async remove(ownerId: string, guestId: string) {
    const guest = await this.assertOwned(ownerId, guestId);
    if (guest.removedAt) return guest;
    const removed = await this.prisma.guest.update({
      where: { id: guestId },
      data: { removedAt: new Date() },
    });
    if (guest.tenancy.userId) {
      await this.notifications.create({
        userId: guest.tenancy.userId,
        type: NotificationType.GUEST_REMOVED,
        title: 'Guest removed',
        body: `${guest.name} was removed — their guest fee stops next cycle.`,
        payload: { tenancyId: guest.tenancyId },
      });
    }
    return removed;
  }

  private async assertTenancyOwned(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
      select: { id: true },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    return tenancy;
  }

  private async assertOwned(ownerId: string, guestId: string) {
    const guest = await this.prisma.guest.findFirst({
      where: { id: guestId, tenancy: { room: { house: { ownerId } } } },
      include: { tenancy: { select: { roomId: true, userId: true } } },
    });
    if (!guest) throw new NotFoundException('Guest not found');
    return guest;
  }
}
