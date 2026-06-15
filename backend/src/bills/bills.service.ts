import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { BillType, Prisma, Role, TenancyStatus } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { withDerivedStatus } from './bill-status';
import { CreateExtraBillDto } from './dto/bills.dto';
import { manilaToday } from './manila-date';

@Injectable()
export class BillsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  /** Owner adds a one-off charge (electricity, water, penalty, ...). */
  async createExtra(
    ownerId: string,
    tenancyId: string,
    dto: CreateExtraBillDto,
  ) {
    const tenancy = await this.assertOwned(ownerId, tenancyId);
    if (tenancy.status === TenancyStatus.ARCHIVED) {
      throw new ConflictException(
        'Archived tenancies cannot receive new charges',
      );
    }
    await this.subscription.assertRoomUnlocked(tenancy.roomId);
    const bill = await this.prisma.bill.create({
      data: {
        tenancyId,
        type: BillType.EXTRA,
        description: dto.description,
        amount: new Prisma.Decimal(dto.amount),
        dueDate: new Date(dto.dueDate),
      },
    });
    return withDerivedStatus({ ...bill, payments: [] }, manilaToday());
  }

  async listForTenancy(ownerId: string, tenancyId: string) {
    await this.assertOwned(ownerId, tenancyId);
    const bills = await this.prisma.bill.findMany({
      where: { tenancyId },
      orderBy: { dueDate: 'desc' },
      include: { payments: { orderBy: { createdAt: 'desc' } } },
    });
    const today = manilaToday();
    return bills.map((bill) => withDerivedStatus(bill, today));
  }

  /** All bills across the logged-in tenant's tenancies. */
  async myBills(userId: string) {
    const bills = await this.prisma.bill.findMany({
      where: { tenancy: { userId } },
      orderBy: { dueDate: 'desc' },
      include: { payments: { orderBy: { createdAt: 'desc' } } },
    });
    const today = manilaToday();
    return bills.map((bill) => withDerivedStatus(bill, today));
  }

  /** Bill with payment history; visible to the bill's tenant and the house owner. */
  async detail(user: AuthUser, billId: string) {
    const bill = await this.prisma.bill.findFirst({
      where: {
        id: billId,
        tenancy:
          user.role === Role.OWNER
            ? { room: { house: { ownerId: user.id } } }
            : { userId: user.id },
      },
      include: {
        payments: { orderBy: { createdAt: 'desc' } },
        tenancy: {
          select: {
            id: true,
            tenantName: true,
            room: {
              select: { name: true, house: { select: { name: true } } },
            },
          },
        },
      },
    });
    if (!bill) throw new NotFoundException('Bill not found');
    return withDerivedStatus(bill, manilaToday());
  }

  private async assertOwned(ownerId: string, tenancyId: string) {
    const tenancy = await this.prisma.tenancy.findFirst({
      where: { id: tenancyId, room: { house: { ownerId } } },
    });
    if (!tenancy) throw new NotFoundException('Tenancy not found');
    return tenancy;
  }
}
