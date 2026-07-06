// bills.dto.spec.ts — CreateExtraBillDto.dueDate must be a PLAIN calendar
// date. `@IsDateString` alone accepted offset datetimes like
// "2026-07-05T22:00:00+02:00" which silently shift the Manila due date when
// truncated into the @db.Date column.
import { validate } from 'class-validator';
import { plainToInstance } from 'class-transformer';
import { CreateExtraBillDto } from './bills.dto';

async function dueDateErrors(dueDate: unknown): Promise<string[]> {
  const dto = plainToInstance(CreateExtraBillDto, {
    description: 'Electricity',
    amount: 450,
    dueDate,
  });
  const errors = await validate(dto);
  return errors
    .filter((e) => e.property === 'dueDate')
    .flatMap((e) => Object.values(e.constraints ?? {}));
}

describe('CreateExtraBillDto.dueDate', () => {
  it('accepts a plain YYYY-MM-DD date', async () => {
    expect(await dueDateErrors('2026-07-05')).toEqual([]);
  });

  it('rejects an offset datetime that would shift the Manila date', async () => {
    const msgs = await dueDateErrors('2026-07-05T22:00:00+02:00');
    expect(msgs.length).toBeGreaterThan(0);
    expect(msgs.some((m) => /plain YYYY-MM-DD/.test(m))).toBe(true);
  });

  it('rejects a UTC datetime (time component not allowed)', async () => {
    const msgs = await dueDateErrors('2026-07-05T00:00:00.000Z');
    expect(msgs.length).toBeGreaterThan(0);
  });

  it('rejects an impossible calendar date ("2026-13-40")', async () => {
    const msgs = await dueDateErrors('2026-13-40');
    expect(msgs.length).toBeGreaterThan(0);
  });

  it('rejects a non-date string', async () => {
    const msgs = await dueDateErrors('next tuesday');
    expect(msgs.length).toBeGreaterThan(0);
  });
});
