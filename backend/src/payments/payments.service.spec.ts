import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { PaymentStatus, Prisma, Role } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import { PaymentsService } from './payments.service';

const OWNER_ID = 'owner-uuid';
const TENANT_ID = 'tenant-uuid';
const PAYMENT_ID = 'payment-uuid';
const BILL_ID = 'bill-uuid';

const OWNER: AuthUser = { id: OWNER_ID, role: Role.OWNER };
const ADMIN: AuthUser = { id: 'admin-uuid', role: Role.ADMIN };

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
const updateManyArgOf = (
  fn: jest.Mock,
): Prisma.PaymentSubmissionUpdateManyArgs => {
  const calls = fn.mock.calls as Prisma.PaymentSubmissionUpdateManyArgs[][];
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
  // Prisma mock for a decision flow: ownership pre-check (findFirst), the
  // conditional PENDING → decided transition (updateMany) + its audit row
  // inside one transaction, and the re-read of the decided row
  // (findUniqueOrThrow). The same updateMany/auditLog mocks back both the
  // root client and the tx client so assertions can use either handle.
  function decisionPrisma(opts: { found?: unknown; updatedCount?: number }) {
    const updateMany = jest
      .fn()
      .mockResolvedValue({ count: opts.updatedCount ?? 1 });
    const auditLog = { create: jest.fn().mockResolvedValue({}) };
    return {
      paymentSubmission: {
        findFirst: jest
          .fn()
          .mockResolvedValue(
            opts.found === undefined ? pendingPayment() : opts.found,
          ),
        updateMany,
        findUniqueOrThrow: jest.fn().mockResolvedValue({
          id: PAYMENT_ID,
          status: PaymentStatus.ACCEPTED,
        }),
      },
      auditLog,
      $transaction: jest.fn(
        (cb: (tx: unknown) => unknown): unknown =>
          cb({ paymentSubmission: { updateMany }, auditLog }),
      ),
      notification: { create: jest.fn().mockResolvedValue({}) },
    };
  }

  it('accepts a pending, owned payment → conditional PENDING transition + notifies tenant', async () => {
    const prisma = decisionPrisma({});
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.accept(OWNER_ID, PAYMENT_ID);

    const arg = updateManyArgOf(prisma.paymentSubmission.updateMany);
    // The write itself is conditional on status still being PENDING.
    expect(arg.where).toEqual({
      id: PAYMENT_ID,
      status: PaymentStatus.PENDING,
    });
    expect(arg.data.status).toBe(PaymentStatus.ACCEPTED);
    expect(arg.data.decidedAt).toBeInstanceOf(Date);
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: TENANT_ID,
        type: 'PAYMENT_DECIDED',
      }),
    );
    // Audit row written in the SAME transaction as the decision, with actor.
    expect(prisma.$transaction).toHaveBeenCalledTimes(1);
    expect(prisma.auditLog.create).toHaveBeenCalledWith({
      data: {
        actorId: OWNER_ID,
        action: 'ACCEPT_PAYMENT',
        targetType: 'PaymentSubmission',
        targetId: PAYMENT_ID,
        metadata: { billId: BILL_ID, amount: '1500' },
      },
    });
  });

  it('throws NotFound for a missing / not-owned payment and never updates', async () => {
    const prisma = decisionPrisma({ found: null });
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.accept(OWNER_ID, PAYMENT_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(prisma.paymentSubmission.updateMany).not.toHaveBeenCalled();
  });

  it('throws Conflict for an already-decided payment (pre-check)', async () => {
    const prisma = decisionPrisma({
      found: { ...pendingPayment(), status: PaymentStatus.ACCEPTED },
    });
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.accept(OWNER_ID, PAYMENT_ID)).rejects.toThrow(
      ConflictException,
    );
    expect(prisma.paymentSubmission.updateMany).not.toHaveBeenCalled();
  });

  it('race: a concurrent decision that wins the write → 409 and NO notification', async () => {
    // The pre-check still saw PENDING, but the conditional updateMany matched
    // 0 rows because the other decision landed first.
    const prisma = decisionPrisma({ updatedCount: 0 });
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.accept(OWNER_ID, PAYMENT_ID)).rejects.toThrow(
      'This payment has already been decided',
    );
    expect(notifications.create).not.toHaveBeenCalled();
    // The loser's transaction aborts before the audit write: no phantom row.
    expect(prisma.auditLog.create).not.toHaveBeenCalled();
  });
});

describe('PaymentsService.reject()', () => {
  // Same shape as accept()'s decisionPrisma: the tx client shares the
  // updateMany/auditLog mocks with the root client.
  function rejectPrisma(updatedCount: number) {
    const updateMany = jest.fn().mockResolvedValue({ count: updatedCount });
    const auditLog = { create: jest.fn().mockResolvedValue({}) };
    return {
      paymentSubmission: {
        findFirst: jest.fn().mockResolvedValue(pendingPayment()),
        updateMany,
        findUniqueOrThrow: jest.fn().mockResolvedValue({
          id: PAYMENT_ID,
          status: PaymentStatus.REJECTED,
        }),
      },
      auditLog,
      $transaction: jest.fn(
        (cb: (tx: unknown) => unknown): unknown =>
          cb({ paymentSubmission: { updateMany }, auditLog }),
      ),
      notification: { create: jest.fn().mockResolvedValue({}) },
    };
  }

  it('rejects a pending payment → conditional transition + reason + notifies', async () => {
    const prisma = rejectPrisma(1);
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.reject(OWNER_ID, PAYMENT_ID, {
      reason: 'Reference does not match',
    });

    const arg = updateManyArgOf(prisma.paymentSubmission.updateMany);
    expect(arg.where).toEqual({
      id: PAYMENT_ID,
      status: PaymentStatus.PENDING,
    });
    expect(arg.data.status).toBe(PaymentStatus.REJECTED);
    expect(arg.data.rejectReason).toBe('Reference does not match');
    expect(arg.data.decidedAt).toBeInstanceOf(Date);
    expect(notifications.create).toHaveBeenCalled();
    // Audit row (with the reason) rides the same transaction.
    expect(prisma.auditLog.create).toHaveBeenCalledWith({
      data: {
        actorId: OWNER_ID,
        action: 'REJECT_PAYMENT',
        targetType: 'PaymentSubmission',
        targetId: PAYMENT_ID,
        metadata: {
          billId: BILL_ID,
          amount: '1500',
          reason: 'Reference does not match',
        },
      },
    });
  });

  it('race: reject after a concurrent accept → 409, NO notification, NO audit', async () => {
    const prisma = rejectPrisma(0);
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(
      svc.reject(OWNER_ID, PAYMENT_ID, { reason: 'too late' }),
    ).rejects.toThrow(ConflictException);
    expect(notifications.create).not.toHaveBeenCalled();
    expect(prisma.auditLog.create).not.toHaveBeenCalled();
  });
});

describe('PaymentsService.detail()', () => {
  it('returns the payment scoped to the owner, in the list-item shape', async () => {
    const findFirst = jest
      .fn()
      .mockResolvedValue({ id: PAYMENT_ID, status: PaymentStatus.PENDING });
    const prisma = { paymentSubmission: { findFirst } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    const result = await svc.detail(OWNER, PAYMENT_ID);

    expect(result).toEqual({ id: PAYMENT_ID, status: PaymentStatus.PENDING });
    const arg = findFirst.mock.calls[0][0] as {
      where: Record<string, unknown>;
      include: unknown;
    };
    // Ownership pushed into the where (repo convention) + voided bills hidden,
    // mirroring the owner list exactly.
    expect(arg.where).toEqual({
      id: PAYMENT_ID,
      bill: {
        voidedAt: null,
        tenancy: { room: { house: { ownerId: OWNER_ID } } },
      },
    });
    // Same include as the list items so the app can reuse one model.
    expect(arg.include).toBeDefined();
  });

  it('admin bypasses the ownership scope (statements pattern)', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: PAYMENT_ID });
    const prisma = { paymentSubmission: { findFirst } };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await svc.detail(ADMIN, PAYMENT_ID);

    const arg = findFirst.mock.calls[0][0] as {
      where: { bill: Record<string, unknown> };
    };
    expect(arg.where.bill).toEqual({ voidedAt: null }); // no ownerId filter
  });

  it("404s another owner's payment", async () => {
    const prisma = {
      paymentSubmission: { findFirst: jest.fn().mockResolvedValue(null) },
    };
    const svc = await buildService(prisma, { saveImage: jest.fn() });

    await expect(svc.detail(OWNER, PAYMENT_ID)).rejects.toThrow(
      NotFoundException,
    );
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

  it('best-effort deletes the stored proof when the DB write fails, then rethrows', async () => {
    const dbError = new Error('connection lost');
    const prisma = {
      bill: { findFirst: jest.fn().mockResolvedValue(unpaidBill()) },
      paymentSubmission: { create: jest.fn().mockRejectedValue(dbError) },
      notification: { create: jest.fn() },
    };
    const uploads = {
      saveImage: jest.fn().mockResolvedValue('proofs/abc.jpg'),
      deleteImage: jest.fn().mockResolvedValue(undefined),
    };
    const svc = await buildService(prisma, uploads);

    await expect(
      svc.submit(TENANT_ID, BILL_ID, { amount: 500 }, file),
    ).rejects.toThrow(dbError);
    // No row references the blob — it must be reclaimed, not orphaned.
    expect(uploads.deleteImage).toHaveBeenCalledWith('proofs/abc.jpg');
    expect(notifications.create).not.toHaveBeenCalled();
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
