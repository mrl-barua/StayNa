import { Prisma, TenancyStatus } from '@prisma/client';

/** Active occupants in a room = non-archived tenancies + active (non-removed) guests. */
export async function countRoomOccupants(
  tx: Prisma.TransactionClient,
  roomId: string,
): Promise<number> {
  const [tenancies, guests] = await Promise.all([
    tx.tenancy.count({
      where: { roomId, status: { not: TenancyStatus.ARCHIVED } },
    }),
    tx.guest.count({
      where: {
        removedAt: null,
        tenancy: { roomId, status: { not: TenancyStatus.ARCHIVED } },
      },
    }),
  ]);
  return tenancies + guests;
}
