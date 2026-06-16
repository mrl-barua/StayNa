import { BadRequestException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Tier, UpgradeRequestStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { AdminService } from './admin.service';

const OWNER_ID = 'owner-uuid';
const REQUEST_ID = 'request-uuid';

async function buildService(prismaMock: object): Promise<AdminService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      AdminService,
      { provide: PrismaService, useValue: prismaMock },
    ],
  }).compile();
  return module.get<AdminService>(AdminService);
}

describe('AdminService.setSubscription', () => {
  it('throws BadRequest when neither tier nor tierPaidThru is given', async () => {
    const update = jest.fn();
    const svc = await buildService({ user: { update } });

    await expect(svc.setSubscription(OWNER_ID, {})).rejects.toThrow(
      BadRequestException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('throws NotFound when the id is not an owner', async () => {
    const update = jest.fn();
    const findFirst = jest.fn().mockResolvedValue(null);
    const svc = await buildService({ user: { findFirst, update } });

    await expect(
      svc.setSubscription(OWNER_ID, { tier: Tier.STANDARD }),
    ).rejects.toThrow(NotFoundException);
    expect(update).not.toHaveBeenCalled();
  });

  it('sets the tier and converts the paid-through string to a Date', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const svc = await buildService({ user: { findFirst, update } });

    await svc.setSubscription(OWNER_ID, {
      tier: Tier.PRO,
      tierPaidThru: '2026-12-31',
    });

    const data = update.mock.calls[0][0].data;
    expect(data.tier).toBe(Tier.PRO);
    expect(data.tierPaidThru).toBeInstanceOf(Date);
    expect((data.tierPaidThru as Date).toISOString()).toBe(
      '2026-12-31T00:00:00.000Z',
    );
  });

  it('passes null through to clear the date and leaves tier undefined', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const update = jest.fn().mockResolvedValue({ id: OWNER_ID });
    const svc = await buildService({ user: { findFirst, update } });

    await svc.setSubscription(OWNER_ID, { tierPaidThru: null });

    const data = update.mock.calls[0][0].data;
    expect(data.tierPaidThru).toBeNull();
    expect(data.tier).toBeUndefined();
  });
});

describe('AdminService.listOverdueOwners', () => {
  it('filters to paid tiers that are unpaid or past due', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ user: { findMany } });

    await svc.listOverdueOwners();

    const where = findMany.mock.calls[0][0].where;
    expect(where.tier).toEqual({ not: Tier.FREE });
    expect(where.OR[0]).toEqual({ tierPaidThru: null });
    expect(where.OR[1].tierPaidThru.lt).toBeInstanceOf(Date);
  });
});

describe('AdminService.listUpgradeRequests', () => {
  it('filters by status when given', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ upgradeRequest: { findMany } });

    await svc.listUpgradeRequests(UpgradeRequestStatus.PENDING);

    expect(findMany.mock.calls[0][0].where).toEqual({
      status: UpgradeRequestStatus.PENDING,
    });
  });

  it('omits the filter when no status is given (lists all)', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ upgradeRequest: { findMany } });

    await svc.listUpgradeRequests();

    expect(findMany.mock.calls[0][0].where).toBeUndefined();
  });
});

describe('AdminService.handleUpgradeRequest', () => {
  it('throws NotFound when the request does not exist', async () => {
    const findUnique = jest.fn().mockResolvedValue(null);
    const update = jest.fn();
    const svc = await buildService({
      upgradeRequest: { findUnique, update },
    });

    await expect(svc.handleUpgradeRequest(REQUEST_ID)).rejects.toThrow(
      NotFoundException,
    );
    expect(update).not.toHaveBeenCalled();
  });

  it('marks the request HANDLED', async () => {
    const findUnique = jest.fn().mockResolvedValue({ id: REQUEST_ID });
    const update = jest.fn().mockResolvedValue({ id: REQUEST_ID });
    const svc = await buildService({
      upgradeRequest: { findUnique, update },
    });

    await svc.handleUpgradeRequest(REQUEST_ID);

    expect(update.mock.calls[0][0].data).toEqual({
      status: UpgradeRequestStatus.HANDLED,
    });
  });
});
