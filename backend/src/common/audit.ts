import { Prisma } from '@prisma/client';

/**
 * Owner money-path audit actions. Kept separate from the admin-side
 * `AuditAction` map (admin.service.ts) — both land in the same append-only
 * AuditLog table, distinguished by the action string.
 */
export const OwnerAuditAction = {
  ACCEPT_PAYMENT: 'ACCEPT_PAYMENT',
  REJECT_PAYMENT: 'REJECT_PAYMENT',
  VOID_BILL: 'VOID_BILL',
  UPDATE_RENT: 'UPDATE_RENT',
  ARCHIVE_TENANCY: 'ARCHIVE_TENANCY',
  TRANSFER_TENANCY: 'TRANSFER_TENANCY',
  ARCHIVE_HOUSE: 'ARCHIVE_HOUSE',
  CREATE_BILL_TEMPLATE: 'CREATE_BILL_TEMPLATE',
  UPDATE_BILL_TEMPLATE: 'UPDATE_BILL_TEMPLATE',
  DEACTIVATE_BILL_TEMPLATE: 'DEACTIVATE_BILL_TEMPLATE',
  CREATE_HOUSE_RULE: 'CREATE_HOUSE_RULE',
  UPDATE_HOUSE_RULE: 'UPDATE_HOUSE_RULE',
  DELETE_HOUSE_RULE: 'DELETE_HOUSE_RULE',
  REORDER_HOUSE_RULES: 'REORDER_HOUSE_RULES',
  CREATE_EXPENSE: 'CREATE_EXPENSE',
  UPDATE_EXPENSE: 'UPDATE_EXPENSE',
  DELETE_EXPENSE: 'DELETE_EXPENSE',
  CANCEL_SUBSCRIPTION: 'CANCEL_SUBSCRIPTION',
  RESUME_SUBSCRIPTION: 'RESUME_SUBSCRIPTION',
  REFUND_ORDER: 'REFUND_ORDER',
  /// System-triggered (daily cron), not a direct owner action — actorId is
  /// still the owner (AuditLog.actorId is non-nullable) with metadata.system:true.
  AUTO_DOWNGRADE: 'AUTO_DOWNGRADE',
} as const;

export interface AuditEntry {
  actorId: string;
  action: string;
  targetType: string; // e.g. 'PaymentSubmission', 'Bill', 'Tenancy'
  targetId?: string | null;
  metadata?: Prisma.InputJsonValue;
}

/** The one delegate this helper needs (satisfied by PrismaService and tx clients). */
export interface AuditWriter {
  auditLog: { create(args: { data: Prisma.AuditLogUncheckedCreateInput }): Promise<unknown> };
}

/**
 * Append one row to the audit trail using the caller's client. Pass a
 * transaction client to make the audit row atomic with the action it records
 * (a money-path decision without its audit row is worse than a rolled-back
 * decision); pass the plain prisma client for standalone use.
 */
export async function appendAudit(
  client: AuditWriter,
  entry: AuditEntry,
): Promise<void> {
  await client.auditLog.create({
    data: {
      actorId: entry.actorId,
      action: entry.action,
      targetType: entry.targetType,
      targetId: entry.targetId ?? null,
      metadata: entry.metadata,
    },
  });
}
