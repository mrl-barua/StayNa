import { ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

/**
 * Cursor pagination, factored out of the payments review queue so every list
 * paginates the same way: order by `(createdAt desc, id desc)` (or another
 * stable key + id tiebreak), over-fetch one row past the page size to detect
 * a further page, and return an `{ items, nextCursor }` envelope where
 * `nextCursor` is the last returned row's id — the value the client passes
 * back as `cursor` (Prisma `cursor: { id }` + `skip: 1`) for the next page,
 * or `null` when the last page has been reached.
 */
export const DEFAULT_PAGE_SIZE = 20;
export const MAX_PAGE_SIZE = 100;

/** Clamp a requested page size to 1..MAX so a stray value can’t pull the whole table. */
export function clampPageSize(limit?: number): number {
  return Math.min(Math.max(limit ?? DEFAULT_PAGE_SIZE, 1), MAX_PAGE_SIZE);
}

/**
 * Slice an over-fetched (`take: limit + 1`) row set into the envelope. The
 * sentinel row only proves a further page exists; it is never returned.
 */
export function toCursorPage<T extends { id: string }>(
  rows: T[],
  limit: number,
): { items: T[]; nextCursor: string | null } {
  const hasMore = rows.length > limit;
  const items = hasMore ? rows.slice(0, limit) : rows;
  const nextCursor = hasMore ? items[items.length - 1].id : null;
  return { items, nextCursor };
}

/**
 * Base query DTO for cursor-paginated lists (mirrors ListPaymentsQueryDto).
 * Module DTOs extend this and add their own filters.
 */
export class CursorPageQueryDto {
  @ApiPropertyOptional({
    example: 20,
    minimum: 1,
    maximum: 100,
    default: 20,
    description:
      'Page size (newest first). Capped so a stray value can’t pull the whole table.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  limit?: number;

  @ApiPropertyOptional({
    description:
      'Opaque cursor (a row id) from the previous page’s nextCursor. Omit for the first page.',
  })
  @IsOptional()
  @IsString()
  cursor?: string;
}
