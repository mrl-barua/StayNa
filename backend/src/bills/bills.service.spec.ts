import { ForbiddenException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { BillType, Prisma, TenancyStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { BillsService } from './bills.service';

const OWNER_ID = 'owner-uuid';
const ROOM_ID = 'room-uuid';
const TENANCY_ID = 'tenancy-uuid';

const EXTRA_DTO = {
  description: 'Electricity',
  amount: 450,
  dueDate: '2026-07-05',
};

async function buildService(
  prismaMock: object,
  subscriptionMock: object,
): Promise<BillsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      BillsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: SubscriptionService, useValue: subscriptionMock },
    ],
  }).compile();
  return module.get<BillsService>(BillsService);
}

describe('BillsService.createExtra() write-guard wiring', () => {
  it('calls assertRoomUnlocked with the tenancy roomId before creating', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: {
        create: jest.fn().mockResolvedValue({
          id: 'bill',
          amount: new Prisma.Decimal(450),
          dueDate: new Date(),
        }),
      },
    };
    const subscription = {
      assertRoomUnlocked: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, subscription);
    await svc.createExtra(OWNER_ID, TENANCY_ID, EXTRA_DTO);
    expect(subscription.assertRoomUnlocked).toHaveBeenCalledWith(ROOM_ID);
    expect(prisma.bill.create).toHaveBeenCalled();
  });

  it('locked room → throws and never creates a bill', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest.fn().mockResolvedValue({
          id: TENANCY_ID,
          roomId: ROOM_ID,
          status: TenancyStatus.ACTIVE,
        }),
      },
      bill: { create: jest.fn() },
    };
    const subscription = {
      assertRoomUnlocked: jest
        .fn()
        .mockRejectedValue(new ForbiddenException('locked')),
    };
    const svc = await buildService(prisma, subscription);
    await expect(
      svc.createExtra(OWNER_ID, TENANCY_ID, EXTRA_DTO),
    ).rejects.toThrow(ForbiddenException);
    expect(prisma.bill.create).not.toHaveBeenCalled();
  });

  it('listForTenancy() is EXEMPT (read) — does NOT call assertRoomUnlocked', async () => {
    const prisma = {
      tenancy: {
        findFirst: jest
          .fn()
          .mockResolvedValue({ id: TENANCY_ID, roomId: ROOM_ID }),
      },
      bill: { findMany: jest.fn().mockResolvedValue([]) },
    };
    const subscription = { assertRoomUnlocked: jest.fn() };
    const svc = await buildService(prisma, subscription);
    await svc.listForTenancy(OWNER_ID, TENANCY_ID);
    expect(subscription.assertRoomUnlocked).not.toHaveBeenCalled();
  });
});

describe('BillsService.createOrderBill', () => {
  it('creates an ORDER bill linked to the order, due today', async () => {
    const create = jest.fn().mockResolvedValue({ id: 'bill-1' });
    const svc = new BillsService(
      { bill: { create } } as unknown as PrismaService,
      {} as SubscriptionService,
    );

    await svc.createOrderBill(
      'tenancy-1',
      'order-1',
      'Order #order-1',
      new Prisma.Decimal(220),
    );

    const arg = create.mock.calls[0][0].data;
    expect(arg.type).toBe(BillType.ORDER);
    expect(arg.tenancyId).toBe('tenancy-1');
    expect(arg.orderId).toBe('order-1');
    expect(arg.amount).toEqual(new Prisma.Decimal(220));
    expect(arg.dueDate).toBeInstanceOf(Date);
  });

  it('uses the provided tx client instead of this.prisma when passed', async () => {
    // Simulate service with its own prisma that has a bill.create
    const servicePrismaCreate = jest.fn();
    const svc = new BillsService(
      { bill: { create: servicePrismaCreate } } as unknown as PrismaService,
      {} as SubscriptionService,
    );

    // Separate tx mock — should be the one called
    const txCreate = jest.fn().mockResolvedValue({ id: 'bill-tx' });
    const tx = {
      bill: { create: txCreate },
    } as unknown as Prisma.TransactionClient;

    await svc.createOrderBill(
      'tenancy-1',
      'order-1',
      'Order #order-1',
      new Prisma.Decimal(220),
      tx,
    );

    // tx.bill.create must have been used — not this.prisma.bill.create
    expect(txCreate).toHaveBeenCalledTimes(1);
    expect(servicePrismaCreate).not.toHaveBeenCalled();

    const arg = txCreate.mock.calls[0][0].data;
    expect(arg.type).toBe(BillType.ORDER);
    expect(arg.amount).toEqual(new Prisma.Decimal(220));
  });
});
