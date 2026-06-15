import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { SubscriptionService } from '../subscription/subscription.service';
import { CreateHouseDto, UpdateHouseDto } from './dto/houses.dto';

@Injectable()
export class HousesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly subscription: SubscriptionService,
  ) {}

  async create(ownerId: string, dto: CreateHouseDto) {
    await this.subscription.assertCanAddHouse(ownerId);
    return this.prisma.boardingHouse.create({
      data: { ownerId, name: dto.name, address: dto.address },
    });
  }

  async list(ownerId: string) {
    const houses = await this.prisma.boardingHouse.findMany({
      where: { ownerId },
      orderBy: { createdAt: 'asc' },
      include: {
        rooms: {
          where: { archivedAt: null },
          select: {
            capacity: true,
            _count: {
              select: { tenancies: { where: { status: { not: 'ARCHIVED' } } } },
            },
          },
        },
      },
    });

    return houses.map(({ rooms, ...house }) => ({
      ...house,
      roomCount: rooms.length,
      totalCapacity: rooms.reduce((sum, r) => sum + r.capacity, 0),
      occupiedSlots: rooms.reduce((sum, r) => sum + r._count.tenancies, 0),
    }));
  }

  async update(ownerId: string, houseId: string, dto: UpdateHouseDto) {
    await this.assertOwned(ownerId, houseId);
    return this.prisma.boardingHouse.update({
      where: { id: houseId },
      data: dto,
    });
  }

  async assertOwned(ownerId: string, houseId: string) {
    const house = await this.prisma.boardingHouse.findFirst({
      where: { id: houseId, ownerId },
    });
    if (!house) throw new NotFoundException('Boarding house not found');
    return house;
  }
}
