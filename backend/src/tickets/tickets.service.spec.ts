import { ConflictException, NotFoundException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { Role, TenancyStatus, TicketCategory, TicketStatus } from '@prisma/client';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import { TicketsService } from './tickets.service';

const OWNER_ID = 'owner-uuid';
const TENANT_ID = 'tenant-uuid';
const TENANCY_ID = 'tenancy-uuid';
const TICKET_ID = 'ticket-uuid';

const notifications = { create: jest.fn() };
const uploads = { saveImage: jest.fn(), deleteImage: jest.fn() };

beforeEach(() => {
  notifications.create.mockReset();
  uploads.saveImage.mockReset();
  uploads.deleteImage.mockReset();
});

async function buildService(prismaMock: object): Promise<TicketsService> {
  const module: TestingModule = await Test.createTestingModule({
    providers: [
      TicketsService,
      { provide: PrismaService, useValue: prismaMock },
      { provide: UploadsService, useValue: uploads },
      { provide: NotificationsService, useValue: notifications },
    ],
  }).compile();
  return module.get<TicketsService>(TicketsService);
}

const ownerUser: AuthUser = { id: OWNER_ID, role: Role.OWNER };
const tenantUser: AuthUser = { id: TENANT_ID, role: Role.TENANT };

const file = (name: string) =>
  ({ buffer: Buffer.from(name), mimetype: 'image/jpeg' }) as Express.Multer.File;

const createDto = () => ({
  category: TicketCategory.MAINTENANCE,
  title: 'Leaking faucet',
  description: 'Drips constantly',
});

describe('TicketsService.create()', () => {
  const activeTenancy = () => ({
    id: TENANCY_ID,
    tenantName: 'Tenant',
    room: { house: { ownerId: OWNER_ID } },
  });

  it('throws Conflict when the user has no active tenancy', async () => {
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(null) },
      ticket: { create: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(
      svc.create(TENANT_ID, createDto(), []),
    ).rejects.toThrow(ConflictException);
    expect(uploads.saveImage).not.toHaveBeenCalled();
    expect(prisma.ticket.create).not.toHaveBeenCalled();
    // Only active tenancies count.
    expect(prisma.tenancy.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { userId: TENANT_ID, status: TenancyStatus.ACTIVE },
      }),
    );
  });

  it('saves each photo under tickets/, creates the ticket and notifies the owner', async () => {
    uploads.saveImage
      .mockResolvedValueOnce('tickets/a.jpg')
      .mockResolvedValueOnce('tickets/b.jpg');
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(activeTenancy()) },
      ticket: { create: jest.fn().mockResolvedValue({ id: TICKET_ID }) },
    };
    const svc = await buildService(prisma);

    const result = await svc.create(TENANT_ID, createDto(), [
      file('one'),
      file('two'),
    ]);

    expect(uploads.saveImage).toHaveBeenCalledTimes(2);
    expect(uploads.saveImage).toHaveBeenNthCalledWith(1, file('one'), 'tickets');
    const createArg = prisma.ticket.create.mock.calls[0][0];
    expect(createArg.data.tenancyId).toBe(TENANCY_ID);
    expect(createArg.data.title).toBe('Leaking faucet');
    expect(createArg.data.photos).toEqual({
      create: [{ path: 'tickets/a.jpg' }, { path: 'tickets/b.jpg' }],
    });
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: OWNER_ID,
        type: 'TICKET_CREATED',
        payload: { ticketId: TICKET_ID },
      }),
    );
    expect(result).toEqual({ id: TICKET_ID });
  });

  it('best-effort deletes the stored photos when the DB write fails, then rethrows', async () => {
    uploads.saveImage
      .mockResolvedValueOnce('tickets/a.jpg')
      .mockResolvedValueOnce('tickets/b.jpg');
    uploads.deleteImage.mockResolvedValue(undefined);
    const dbError = new Error('insert failed');
    const prisma = {
      tenancy: { findFirst: jest.fn().mockResolvedValue(activeTenancy()) },
      ticket: { create: jest.fn().mockRejectedValue(dbError) },
    };
    const svc = await buildService(prisma);

    await expect(
      svc.create(TENANT_ID, createDto(), [file('one'), file('two')]),
    ).rejects.toThrow(dbError);

    // No ticket row references the blobs — both must be reclaimed.
    expect(uploads.deleteImage).toHaveBeenCalledWith('tickets/a.jpg');
    expect(uploads.deleteImage).toHaveBeenCalledWith('tickets/b.jpg');
    expect(notifications.create).not.toHaveBeenCalled();
  });
});

// Minimal ticket row for list assertions — only the id matters to the cursor.
const row = (id: string) => ({ id, status: TicketStatus.OPEN });

describe('TicketsService.listForTenant()', () => {
  it('scopes to the tenant userId with no status filter, paginating with the sentinel over-fetch', async () => {
    const findMany = jest.fn().mockResolvedValue([row('a'), row('b')]);
    const svc = await buildService({ ticket: { findMany } });

    const result = await svc.listForTenant(TENANT_ID);

    const arg = findMany.mock.calls[0][0];
    expect(arg.where).toEqual({ tenancy: { userId: TENANT_ID } });
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.take).toBe(21); // limit (20) + 1 sentinel
    expect(arg.skip).toBeUndefined();
    expect(arg.cursor).toBeUndefined();
    // Two rows, fewer than the page size → no further page.
    expect(result.items).toHaveLength(2);
    expect(result.nextCursor).toBeNull();
  });

  it('applies the optional status filter', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForTenant(TENANT_ID, { status: TicketStatus.OPEN });

    expect(findMany.mock.calls[0][0].where).toEqual({
      tenancy: { userId: TENANT_ID },
      status: TicketStatus.OPEN,
    });
  });

  it('honors a custom limit and returns nextCursor when more rows exist', async () => {
    // limit 2 → take 3; three rows back means a third page item exists.
    const findMany = jest
      .fn()
      .mockResolvedValue([row('a'), row('b'), row('c')]);
    const svc = await buildService({ ticket: { findMany } });

    const result = await svc.listForTenant(TENANT_ID, { limit: 2 });

    expect(findMany.mock.calls[0][0].take).toBe(3);
    expect(result.items.map((t) => t.id)).toEqual(['a', 'b']);
    expect(result.nextCursor).toBe('b'); // last returned id, not the sentinel
  });

  it('advances past a cursor (cursor + skip:1) for the next page', async () => {
    const findMany = jest.fn().mockResolvedValue([row('c'), row('d')]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForTenant(TENANT_ID, { limit: 2, cursor: 'b' });

    const arg = findMany.mock.calls[0][0];
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1); // skip the cursor row itself
  });
});

describe('TicketsService.listForOwner()', () => {
  it('scopes to the owner via room.house.ownerId, paginating with the sentinel over-fetch', async () => {
    const findMany = jest.fn().mockResolvedValue([row('a')]);
    const svc = await buildService({ ticket: { findMany } });

    const result = await svc.listForOwner(OWNER_ID);

    const arg = findMany.mock.calls[0][0];
    expect(arg.where).toEqual({
      tenancy: { room: { house: { ownerId: OWNER_ID } } },
    });
    expect(arg.orderBy).toEqual([{ createdAt: 'desc' }, { id: 'desc' }]);
    expect(arg.take).toBe(21);
    expect(result.items).toHaveLength(1);
    expect(result.nextCursor).toBeNull();
  });

  it('applies the optional status filter alongside the ownership scope', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForOwner(OWNER_ID, { status: TicketStatus.RESOLVED });

    expect(findMany.mock.calls[0][0].where).toEqual({
      tenancy: { room: { house: { ownerId: OWNER_ID } } },
      status: TicketStatus.RESOLVED,
    });
  });

  it('houseId narrows the room scope while ownerId stays in the same where (IDOR-safe)', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForOwner(OWNER_ID, { houseId: 'house-uuid' });

    // A foreign houseId can only intersect to nothing — never widen access.
    expect(findMany.mock.calls[0][0].where).toEqual({
      tenancy: { room: { houseId: 'house-uuid', house: { ownerId: OWNER_ID } } },
    });
  });

  it('composes houseId with the status filter', async () => {
    const findMany = jest.fn().mockResolvedValue([]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForOwner(OWNER_ID, {
      status: TicketStatus.OPEN,
      houseId: 'house-uuid',
    });

    expect(findMany.mock.calls[0][0].where).toEqual({
      tenancy: { room: { houseId: 'house-uuid', house: { ownerId: OWNER_ID } } },
      status: TicketStatus.OPEN,
    });
  });

  it('clamps an over-max limit to 100 and returns nextCursor when a sentinel row comes back', async () => {
    // 101 rows back (the clamped take) → a further page exists.
    const rows = Array.from({ length: 101 }, (_, i) => row(`t${i}`));
    const findMany = jest.fn().mockResolvedValue(rows);
    const svc = await buildService({ ticket: { findMany } });

    const result = await svc.listForOwner(OWNER_ID, { limit: 9999 });

    expect(findMany.mock.calls[0][0].take).toBe(101); // 100 + 1
    expect(result.items).toHaveLength(100);
    expect(result.nextCursor).toBe('t99'); // last returned id, not the sentinel
  });

  it('advances past a cursor (cursor + skip:1) for the next page', async () => {
    const findMany = jest.fn().mockResolvedValue([row('c')]);
    const svc = await buildService({ ticket: { findMany } });

    await svc.listForOwner(OWNER_ID, { limit: 2, cursor: 'b' });

    const arg = findMany.mock.calls[0][0];
    expect(arg.cursor).toEqual({ id: 'b' });
    expect(arg.skip).toBe(1);
  });
});

describe('TicketsService.detail()', () => {
  it('scopes by owner visibility (room.house.ownerId)', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: TICKET_ID });
    const svc = await buildService({ ticket: { findFirst } });

    await svc.detail(ownerUser, TICKET_ID);

    expect(findFirst.mock.calls[0][0].where).toEqual({
      id: TICKET_ID,
      tenancy: { room: { house: { ownerId: OWNER_ID } } },
    });
  });

  it('scopes by tenant visibility (userId)', async () => {
    const findFirst = jest.fn().mockResolvedValue({ id: TICKET_ID });
    const svc = await buildService({ ticket: { findFirst } });

    await svc.detail(tenantUser, TICKET_ID);

    expect(findFirst.mock.calls[0][0].where).toEqual({
      id: TICKET_ID,
      tenancy: { userId: TENANT_ID },
    });
  });

  it('throws NotFound for an invisible / missing ticket', async () => {
    const svc = await buildService({
      ticket: { findFirst: jest.fn().mockResolvedValue(null) },
    });

    await expect(svc.detail(tenantUser, TICKET_ID)).rejects.toThrow(
      NotFoundException,
    );
  });
});

describe('TicketsService.updateStatus()', () => {
  const ticketRow = (over: object = {}) => ({
    id: TICKET_ID,
    title: 'Leaking faucet',
    status: TicketStatus.OPEN,
    tenancy: { userId: TENANT_ID },
    ...over,
  });

  it('throws NotFound for a missing / not-owned ticket', async () => {
    const prisma = {
      ticket: {
        findFirst: jest.fn().mockResolvedValue(null),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma);

    await expect(
      svc.updateStatus(OWNER_ID, TICKET_ID, {
        status: TicketStatus.IN_PROGRESS,
      }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.ticket.update).not.toHaveBeenCalled();
  });

  it('throws Conflict when the status is unchanged', async () => {
    const prisma = {
      ticket: {
        findFirst: jest.fn().mockResolvedValue(ticketRow()),
        update: jest.fn(),
      },
    };
    const svc = await buildService(prisma);

    await expect(
      svc.updateStatus(OWNER_ID, TICKET_ID, { status: TicketStatus.OPEN }),
    ).rejects.toThrow(ConflictException);
    expect(prisma.ticket.update).not.toHaveBeenCalled();
  });

  it('updates the status and notifies the tenant', async () => {
    const prisma = {
      ticket: {
        findFirst: jest.fn().mockResolvedValue(ticketRow()),
        update: jest.fn().mockResolvedValue({ id: TICKET_ID }),
      },
    };
    const svc = await buildService(prisma);

    const result = await svc.updateStatus(OWNER_ID, TICKET_ID, {
      status: TicketStatus.IN_PROGRESS,
    });

    expect(prisma.ticket.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: TICKET_ID },
        data: { status: TicketStatus.IN_PROGRESS },
      }),
    );
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: TENANT_ID,
        type: 'TICKET_UPDATED',
        payload: { ticketId: TICKET_ID },
      }),
    );
    expect(result).toEqual({ id: TICKET_ID });
  });

  it('does not notify when the tenancy has no registered user', async () => {
    const prisma = {
      ticket: {
        findFirst: jest
          .fn()
          .mockResolvedValue(ticketRow({ tenancy: { userId: null } })),
        update: jest.fn().mockResolvedValue({ id: TICKET_ID }),
      },
    };
    const svc = await buildService(prisma);

    await svc.updateStatus(OWNER_ID, TICKET_ID, {
      status: TicketStatus.RESOLVED,
    });

    expect(notifications.create).not.toHaveBeenCalled();
  });
});

describe('TicketsService.addComment()', () => {
  const ticketRow = (over: object = {}) => ({
    id: TICKET_ID,
    title: 'Leaking faucet',
    tenancy: {
      userId: TENANT_ID,
      room: { house: { ownerId: OWNER_ID } },
    },
    ...over,
  });

  it('throws NotFound for a missing / invisible ticket', async () => {
    const prisma = {
      ticket: { findFirst: jest.fn().mockResolvedValue(null) },
      ticketComment: { create: jest.fn() },
    };
    const svc = await buildService(prisma);

    await expect(
      svc.addComment(tenantUser, TICKET_ID, { body: 'hi' }),
    ).rejects.toThrow(NotFoundException);
    expect(prisma.ticketComment.create).not.toHaveBeenCalled();
  });

  it('routes an owner comment to the tenant', async () => {
    const prisma = {
      ticket: { findFirst: jest.fn().mockResolvedValue(ticketRow()) },
      ticketComment: {
        create: jest
          .fn()
          .mockResolvedValue({ id: 'c1', author: { name: 'Owner' } }),
      },
    };
    const svc = await buildService(prisma);

    await svc.addComment(ownerUser, TICKET_ID, { body: 'on it' });

    expect(prisma.ticketComment.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { ticketId: TICKET_ID, authorId: OWNER_ID, body: 'on it' },
      }),
    );
    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: TENANT_ID,
        type: 'TICKET_COMMENTED',
      }),
    );
  });

  it('routes a tenant comment to the owner', async () => {
    const prisma = {
      ticket: { findFirst: jest.fn().mockResolvedValue(ticketRow()) },
      ticketComment: {
        create: jest
          .fn()
          .mockResolvedValue({ id: 'c1', author: { name: 'Tenant' } }),
      },
    };
    const svc = await buildService(prisma);

    await svc.addComment(tenantUser, TICKET_ID, { body: 'thanks' });

    expect(notifications.create).toHaveBeenCalledWith(
      expect.objectContaining({ userId: OWNER_ID, type: 'TICKET_COMMENTED' }),
    );
  });

  it('does not notify when the owner comments but the tenant never registered', async () => {
    const prisma = {
      ticket: {
        findFirst: jest.fn().mockResolvedValue(
          ticketRow({
            tenancy: { userId: null, room: { house: { ownerId: OWNER_ID } } },
          }),
        ),
      },
      ticketComment: {
        create: jest
          .fn()
          .mockResolvedValue({ id: 'c1', author: { name: 'Owner' } }),
      },
    };
    const svc = await buildService(prisma);

    await svc.addComment(ownerUser, TICKET_ID, { body: 'on it' });

    expect(notifications.create).not.toHaveBeenCalled();
  });
});
