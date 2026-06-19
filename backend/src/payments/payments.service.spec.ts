import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PaymentStatus, Prisma } from '@prisma/client';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import { PaymentsService } from './payments.service';

const OWNER_ID = 'owner-uuid';
const TENANT_ID = 'tenant-uuid';
const PAYMENT_ID = 'payment-uuid';
const BILL_ID = 'bill-uuid';

const pendingPayment = () => ({
  id: PAYMENT_ID,
  status: PaymentStatus.PENDING,
  amount: new Prisma.Decimal(1500),
  bill: {
    id: BILL_ID,
    description: 'Rent — June 2026',
    tenancy: { userId: TENANT_ID },
  },
});

// Notifications now route through NotificationsService.create (not prisma
// directly); a shared mock, reset per test, lets assertions check what's emitted.
const notifications = { create: jest.fn() };
beforeEach(() => notifications.create.mockReset());

async function buildService(
  prismaMock: object,
  uploadsMock: object,
): Promise<PaymentsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      PaymentsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: UploadsService, useValue: uploadsMock },
      { provide: NotificationsService, useValue: notifications },
    ],
  }).compile();
  return module.get<PaymentsService>(PaymentsService);
}

// First call's first argument of a mocked Prisma write, typed so `.where`/
// `.data` assertions stay safe (the raw mock-call tuple is `any`).
const updateArgOf = (fn: jest.Mock): Prisma.PaymentSubmissionUpdateArgs => {
  const calls = fn.mock.calls as Prisma.PaymentSubmissionUpdateArgs[][];
  return calls[0][0];
};
const createArgOf = (fn: jest.Mock): Prisma.PaymentSubmissionCreateArgs => {
  const calls = fn.mock.calls as Prisma.PaymentSubmissionCreateArgs[][];
  return calls[0][0];
};

describe('PaymentsService.listForOwner()', () => {
  const ownerWhere = {
    bill: {
      voidedAt: null,
      tenancy: { room: { house: { ownerId: OWNER_ID } } },
    },
  };
  const row = (id: string) => ({ id, status: PaymentStatus.PENDING });
  // The first `findMany` argument, typed so assertions on take/cursor/where
  // stay safe (the bare mock-call tuple is `any`).
  const firstArg = (
    findMany: jest.Mock,
  ): Prisma.PaymentSubmissionFindManyArgs => {
    const calls = findMany.mock
      .calls as Prisma.PaymentSubmissionFindManyArgs[][];
    return calls[0][0];
  };

  it('defaults to a page size of 20, over-fetching one row to detect more', async () => {
    const findMany = jest.fn().mockResolvedValue([row('a'), row('b')]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    const result = await svc.listForOwner(OWNER_ID, {});

    const arg = firstArg(findMany);
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.skip).toBeUndefined();
    expect(arg.cursor).toBeUndefined();
    // Two rows, fewer than the page size → no further page.
    expect(result.items).toHaveLength(2);
    expect(result.nextCursor).toBeNull();
  });

  it('honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const findMany = jest
      .fn()
      .mockResolvedValue([row('a'), row('b'), row('c')]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    const result = await svc.listForOwner(OWNER_ID, { limit: 2 });

    expect(firstArg(findMany).take).toBe(3);
    expect(result.items.map((p) => p.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('clamps an over-max limit to 100', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.listForOwner(OWNER_ID, { limit: 9999 });

    expect(firstArg(findMany).take).toBe(101); // 100 + 1
  });

  it('advances past a cursor (cursor + skip:1) for the next page', async () => {
    const findMany = jest.fn().mockResolvedValue([row('c'), row('d')]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.listForOwner(OWNER_ID, { limit: 2, cursor: 'b' });

    const arg = firstArg(findMany);
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
  });

  it('still applies the status filter alongside the ownership scope', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.listForOwner(OWNER_ID, { status: PaymentStatus.PENDING });

    expect(firstArg(findMany).where).toEqual({
      ...ownerWhere,
      status: PaymentStatus.PENDING,
    });
  });

  it('scopes strictly to the caller (no status → ownership where only)', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const prisma = { paymentSubmission: { findMany } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.listForOwner(OWNER_ID, {});

    expect(firstArg(findMany).where).toEqual(ownerWhere);
  });
});

describe('PaymentsService.accept()', () => {
  it('accepts a pending, owned payment → ACCEPTED + decidedAt + notifies tenant', async () => {
    const prisma = {
      paymentSubmission: {
        findFirst: jest.fn().mockResolvedValue(pendingPayment()),
        update: jest.fn().mockResolvedValue({
          id: PAYMENT_ID,
          status: PaymentStatus.ACCEPTED,
        }),
      },
      notification: { create: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.accept(OWNER_ID, PAYMENT_ID);

    const updateArg = updateArgOf(prisma.paymentSubmission.update);
    expect(updateArg.where).toEqual({ id: PAYMENT_ID });
    expect(updateArg.data.status).toBe(PaymentStatus.ACCEPTED);
    expect(updateArg.data.decidedAt).toBeInstanceOf(Date);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: TENANT_ID,
        type: 'PAYMENT_DECIDED',
      }),
    );
  });

  it('throws NotFound for a missing / not-owned payment and never updates', async () => {
    const prisma = {
      paymentSubmission: {
        findFirst: jest.fn().mockResolvedValue(null),
        update: jest.fn(),
      },
      notification: { create: jest.fn() },
    };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.accept(OWNER_ID, PAYMENT_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(prisma.paymentSubmission.update).not.toHaveBeenCalled();
  });

  it('throws Conflict for an already-decided payment', async () => {
    const prisma = {
      paymentSubmission: {
        findFirst: jest.fn().mockResolvedValue({
          ...pendingPayment(),
          status: PaymentStatus.ACCEPTED,
        }),
        update: jest.fn(),
      },
      notification: { create: jest.fn() },
    };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.accept(OWNER_ID, PAYMENT_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.paymentSubmission.update).not.toHaveBeenCalled();
  });
});

describe('PaymentsService.reject()', () => {
  it('rejects a pending payment → REJECTED + reason + decidedAt + notifies', async () => {
    const prisma = {
      paymentSubmission: {
        findFirst: jest.fn().mockResolvedValue(pendingPayment()),
        update: jest.fn().mockResolvedValue({
          id: PAYMENT_ID,
          status: PaymentStatus.REJECTED,
        }),
      },
      notification: { create: jest.fn().mockResolvedValue({}) },
    };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.reject(OWNER_ID, PAYMENT_ID, {
      reason: 'Reference does not match',
    });

    const updateArg = updateArgOf(prisma.paymentSubmission.update);
    expect(updateArg.data.status).toBe(PaymentStatus.REJECTED);
    expect(updateArg.data.rejectReason).toBe('Reference does not match');
    expect(updateArg.data.decidedAt).toBeInstanceOf(Date);
    expect(notifications.create).toHaveBeenCalled();
  });
});

describe('PaymentsService.submit()', () => {
  const file = {
    buffer: Buffer.from('proof'),
    mimetype: 'image/jpeg',
  } as Express.Multer.File;

  const unpaidBill = () => ({
    id: BILL_ID,
    amount: new Prisma.Decimal(1000),
    dueDate: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
    payments: [],
    tenancy: {
      tenantName: 'Tenant',
      room: { house: { ownerId: OWNER_ID } },
    },
  });

  it('saves the proof, creates a PENDING submission and notifies the owner', async () => {
    const prisma = {
      bill: { findFirst: jest.fn().mockResolvedValue(unpaidBill()) },
      paymentSubmission: {
        create: jest.fn().mockResolvedValue({ id: 'sub' }),
      },
      notification: { create: jest.fn().mockResolvedValue({}) },
    };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('proofs/abc.jpg'),
    };
    const svc = await buildService(prisma, uploads);

    await svc.submit(TENANT_ID, BILL_ID, { amount: 500 }, file);

    expect(uploads.saveImage).toHaveBeenCalledWith(file, 'proofs');
    const createArg = createArgOf(prisma.paymentSubmission.create);
    expect(createArg.data.billId).toBe(BILL_ID);
    expect(createArg.data.proofPath).toBe('proofs/abc.jpg');
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({ type: 'PAYMENT_SUBMITTED' }),
    );
  });

  it('throws Conflict on an already-paid bill and never stores a proof', async () => {
    const paidBill = {
      ...unpaidBill(),
      payments: [
        { amount: new Prisma.Decimal(1000), status: PaymentStatus.ACCEPTED },
      ],
    };
    const prisma = {
      bill: { findFirst: jest.fn().mockResolvedValue(paidBill) },
      paymentSubmission: { create: jest.fn() },
      notification: { create: jest.fn() },
    };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await expect(
      svc.submit(TENANT_ID, BILL_ID, { amount: 500 }, file),
    ).rejects.toThrow(ConflictException);
    expect(uploads.saveImage).not.toHaveBeenCalled();
    expect(prisma.paymentSubmission.create).not.toHaveBeenCalled();
  });

  it('throws NotFound for a missing or voided bill', async () => {
    const prisma = {
      bill: { findFirst: jest.fn().mockResolvedValue(null) },
      paymentSubmission: { create: jest.fn() },
      notification: { create: jest.fn() },
    };
    const uploads = { saveImage: jest.fn() };
    const svc = await buildService(prisma, uploads);

    await expect(
      svc.submit(TENANT_ID, BILL_ID, { amount: 500 }, file),
    ).rejects.toThrow(NotFoundException);
    expect(uploads.saveImage).not.toHaveBeenCalled();
  });
});
