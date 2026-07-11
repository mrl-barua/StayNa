import { ForbiddenException, Injectable } from '@nestjs/common';
import { Prisma, TenancyStatus, Tier } from '@prisma/client';
import { withDerivedStatus } from '../bills/bill-status';
import { manilaToday } from '../bills/manila-date';
import { PrismaService } from '../prisma/prisma.service';
import {
  ArrearsBill,
  ArrearsReport,
  BucketKey,
  BucketTotals,
} from './dto/arrears.dto';

const ZERO = new Prisma.Decimal(0);

function bucketFor(daysPastDue: number): BucketKey {
  if (daysPastDue <= 30) return 'b1_30';
  if (daysPastDue <= 60) return 'b31_60';
  if (daysPastDue <= 90) return 'b61_90';
  return 'b90';
}

/** Mutable accumulator: Decimal per bucket + Decimal total. */
class Buckets {
  b1_30 = ZERO;
  b31_60 = ZERO;
  b61_90 = ZERO;
  b90 = ZERO;
  total = ZERO;
  add(bucket: BucketKey, amount: Prisma.Decimal) {
    this[bucket] = this[bucket].plus(amount);
    this.total = this.total.plus(amount);
  }
  toJson(): { byBucket: BucketTotals; total: string } {
    return {
      byBucket: {
        b1_30: this.b1_30.toFixed(2),
        b31_60: this.b31_60.toFixed(2),
        b61_90: this.b61_90.toFixed(2),
        b90: this.b90.toFixed(2),
      },
      total: this.total.toFixed(2),
    };
  }
}

interface TenantAcc {
  tenancyId: string;
  tenantName: string | null;
  movedOut: boolean;
  buckets: Buckets;
  bills: ArrearsBill[];
}
interface HouseAcc {
  houseId: string;
  houseName: string;
  buckets: Buckets;
  tenants: Map<string, TenantAcc>;
}

@Injectable()
export class ReportsService {
  constructor(private readonly prisma: PrismaService) {}

  /** Owner collections worklist: overdue debt by house → tenant → bills, aged. PRO-gated. */
  async arrears(ownerId: string): Promise<ArrearsReport> {
    const owner = await this.prisma.user.findUniqueOrThrow({
      where: { id: ownerId },
      select: { tier: true },
    });
    if (owner.tier !== Tier.PRO) {
      throw new ForbiddenException(
        'Reports are a Pro feature. Upgrade to Pro to see your arrears report.',
      );
    }

    const today = manilaToday();
    // No tenancy.status filter — moved-out debtors must appear.
    const bills = await this.prisma.bill.findMany({
      where: { voidedAt: null, tenancy: { room: { house: { ownerId } } } },
      select: {
        id: true,
        type: true,
        amount: true,
        dueDate: true,
        payments: { select: { amount: true, status: true } },
        tenancy: {
          select: {
            id: true,
            status: true,
            tenantName: true,
            graceDays: true,
            user: { select: { name: true } },
            room: { select: { house: { select: { id: true, name: true } } } },
          },
        },
      },
    });

    const houses = new Map<string, HouseAcc>();
    const grand = new Buckets();

    for (const bill of bills) {
      const derived = withDerivedStatus(bill, today, bill.tenancy?.graceDays);
      const remaining = bill.amount.minus(derived.approvedTotal);
      if (derived.status !== 'OVERDUE' || !remaining.gt(0)) continue;

      const daysPastDue = Math.floor(
        (today.getTime() - bill.dueDate.getTime()) / 86_400_000,
      );
      const bucket = bucketFor(daysPastDue);

      const h = bill.tenancy.room.house;
      let houseAcc = houses.get(h.id);
      if (!houseAcc) {
        houseAcc = {
          houseId: h.id,
          houseName: h.name,
          buckets: new Buckets(),
          tenants: new Map(),
        };
        houses.set(h.id, houseAcc);
      }
      const tn = bill.tenancy;
      let tenantAcc = houseAcc.tenants.get(tn.id);
      if (!tenantAcc) {
        tenantAcc = {
          tenancyId: tn.id,
          // Unregistered tenants have no user row — fall back to the name the
          // owner entered on the tenancy so the worklist never shows a blank.
          tenantName: tn.user?.name ?? tn.tenantName ?? null,
          movedOut: tn.status === TenancyStatus.ARCHIVED,
          buckets: new Buckets(),
          bills: [],
        };
        houseAcc.tenants.set(tn.id, tenantAcc);
      }

      tenantAcc.bills.push({
        billId: bill.id,
        type: bill.type,
        dueDate: bill.dueDate.toISOString(),
        daysPastDue,
        bucket,
        remaining: remaining.toFixed(2),
      });
      tenantAcc.buckets.add(bucket, remaining);
      houseAcc.buckets.add(bucket, remaining);
      grand.add(bucket, remaining);
    }

    // Sort: houses by total desc → tenants by total desc → bills oldest-first.
    const houseList = [...houses.values()]
      .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
      .map((h) => ({
        houseId: h.houseId,
        houseName: h.houseName,
        totals: h.buckets.toJson(),
        tenants: [...h.tenants.values()]
          .sort((a, b) => b.buckets.total.cmp(a.buckets.total))
          .map((t) => ({
            tenancyId: t.tenancyId,
            tenantName: t.tenantName,
            movedOut: t.movedOut,
            totals: t.buckets.toJson(),
            bills: t.bills.sort((a, b) => b.daysPastDue - a.daysPastDue),
          })),
      }));

    return { totals: grand.toJson(), houses: houseList };
  }
}
