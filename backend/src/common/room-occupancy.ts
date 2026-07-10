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

/**
 * Active occupants across a whole house = non-archived tenancies + active
 * (non-removed) guests in any of its rooms. Same occupant definition as
 * {@link countRoomOccupants}, lifted to the house level — used by the
 * house-archive guard so a house can only be archived once every room is empty.
 */
export async function countHouseOccupants(
  tx: Prisma.TransactionClient,
  houseId: string,
): Promise<number> {
  const [tenancies, guests] = await Promise.all([
    tx.tenancy.count({
      where: { room: { houseId }, status: { not: TenancyStatus.ARCHIVED } },
    }),
    tx.guest.count({
      where: {
        removedAt: null,
        tenancy: { room: { houseId }, status: { not: TenancyStatus.ARCHIVED } },
      },
    }),
  ]);
  return tenancies + guests;
}

/**
 * Reusable include/select fragment for a room's occupying tenancies with their
 * active-guest counts. Every occupancy READ (rooms list/detail, houses
 * list/overview, vacancies, tenancies/me) folds this via
 * {@link occupantsFromTenancies} so reads agree with the write-side
 * {@link countRoomOccupants} — guests take a slot too.
 */
export const OCCUPANT_TENANCIES = {
  where: { status: { not: TenancyStatus.ARCHIVED } },
  select: { _count: { select: { guests: { where: { removedAt: null } } } } },
} as const;

/** Occupants = one slot per occupying tenancy + one per active guest. */
export function occupantsFromTenancies(
  tenancies: { _count: { guests: number } }[],
): number {
  return tenancies.reduce((sum, t) => sum + 1 + t._count.guests, 0);
}
