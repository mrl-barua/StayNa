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

    const updateArg = prisma.paymentSubmission.update.mock.calls[0][0];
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

    const updateArg = prisma.paymentSubmission.update.mock.calls[0][0];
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
    const createArg = prisma.paymentSubmission.create.mock.calls[0][0];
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
