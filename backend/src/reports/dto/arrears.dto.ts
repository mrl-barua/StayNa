export type BucketKey = 'b1_30' | 'b31_60' | 'b61_90' | 'b90';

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
