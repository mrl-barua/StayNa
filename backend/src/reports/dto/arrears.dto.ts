import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsUUID } from 'class-validator';

export type BucketKey = 'b1_30' | 'b31_60' | 'b61_90' | 'b90';

/**
 * `GET /reports/arrears{,.pdf,.csv,.xlsx}` query. Arrears is point-in-time
 * (no date range) — `houseId` is the only filter, scoped to the caller's
 * houses like OwnerBillsQueryDto.houseId (a foreign id simply matches nothing).
 */
export class ArrearsQueryDto {
  @ApiPropertyOptional({
    description: "Only this house's arrears (scoped to the caller's houses).",
  })
  @IsOptional()
  @IsUUID()
  houseId?: string;
}

export interface BucketTotals {
  b1_30: string;
  b31_60: string;
  b61_90: string;
  b90: string;
}

export interface ArrearsBill {
  billId: string;
  type: string;
  dueDate: string;
  daysPastDue: number;
  bucket: BucketKey;
  remaining: string;
}

export interface ArrearsTenant {
  tenancyId: string;
  tenantName: string | null;
  movedOut: boolean;
  totals: { byBucket: BucketTotals; total: string };
  bills: ArrearsBill[];
}

export interface ArrearsHouse {
  houseId: string;
  houseName: string;
  totals: { byBucket: BucketTotals; total: string };
  tenants: ArrearsTenant[];
}

export interface ArrearsReport {
  totals: { byBucket: BucketTotals; total: string };
  houses: ArrearsHouse[];
}
