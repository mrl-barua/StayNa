import {
  ArgumentsHost,
  ConflictException,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AllExceptionsFilter } from './all-exceptions.filter';

interface CapturedResponse {
  statusCode?: number;
  body?: Record<string, unknown>;
}

function buildHost(captured: CapturedResponse): ArgumentsHost {
  const res: {
    status: (code: number) => typeof res;
    json: (body: Record<string, unknown>) => typeof res;
  } = {
    status: jest.fn((code: number): typeof res => {
      captured.statusCode = code;
      return res;
    }),
    json: jest.fn((body: Record<string, unknown>): typeof res => {
      captured.body = body;
      return res;
    }),
  };
  const req = {
    method: 'POST',
    originalUrl: '/admin/owners',
    url: '/admin/owners',
  };
  return {
    switchToHttp: () => ({ getResponse: () => res, getRequest: () => req }),
  } as unknown as ArgumentsHost;
}

const prismaError = (code: string) =>
  new Prisma.PrismaClientKnownRequestError(
    'DB constraint blew up: User_email_key',
    {
      code,
      clientVersion: 'test',
    },
  );

describe('AllExceptionsFilter', () => {
  let filter: AllExceptionsFilter;
  let captured: CapturedResponse;
  let stdout: jest.SpyInstance;
  let stderr: jest.SpyInstance;

  beforeEach(() => {
    filter = new AllExceptionsFilter();
    captured = {};
    // The filter writes structured log lines directly; keep test output clean.
    stdout = jest.spyOn(process.stdout, 'write').mockReturnValue(true);
    stderr = jest.spyOn(process.stderr, 'write').mockReturnValue(true);
  });

  afterEach(() => {
    stdout.mockRestore();
    stderr.mockRestore();
  });

  it('keeps an HttpException status/message and the envelope shape', () => {
    filter.catch(
      new ConflictException('Email is already registered'),
      buildHost(captured),
    );

    expect(captured.statusCode).toBe(409);
    expect(captured.body).toMatchObject({
      statusCode: 409,
      error: 'Conflict',
      message: 'Email is already registered',
      path: '/admin/owners',
    });
    expect(typeof captured.body?.timestamp).toBe('string');
  });

  it('maps an escaped Prisma P2002 to 409 without leaking Prisma internals', () => {
    filter.catch(prismaError('P2002'), buildHost(captured));

    expect(captured.statusCode).toBe(409);
    expect(captured.body).toMatchObject({
      statusCode: 409,
      error: 'Conflict',
      message: 'A record with this value already exists',
    });
    // Prisma's own message (model/index names) must not reach the client.
    expect(JSON.stringify(captured.body)).not.toContain('User_email_key');
    // 4xx path: logged as a warn line, not an error with a stack.
    expect(stdout).toHaveBeenCalled();
    expect(stderr).not.toHaveBeenCalled();
  });

  it('maps an escaped Prisma P2025 to 404', () => {
    filter.catch(prismaError('P2025'), buildHost(captured));

    expect(captured.statusCode).toBe(404);
    expect(captured.body).toMatchObject({
      statusCode: 404,
      error: 'Not Found',
      message: 'Record not found',
    });
  });

  it('leaves unmapped Prisma codes as a generic 500', () => {
    filter.catch(prismaError('P2003'), buildHost(captured));

    expect(captured.statusCode).toBe(500);
    expect(captured.body).toMatchObject({
      statusCode: 500,
      error: 'Internal Server Error',
      message: 'Something went wrong',
    });
    expect(stderr).toHaveBeenCalled();
  });

  it('turns any other error into a generic 500 (internals logged, never leaked)', () => {
    filter.catch(new Error('secret internal detail'), buildHost(captured));

    expect(captured.statusCode).toBe(500);
    expect(JSON.stringify(captured.body)).not.toContain(
      'secret internal detail',
    );
    expect(stderr).toHaveBeenCalled();
  });

  it('a Nest NotFoundException is untouched by the Prisma mapping', () => {
    filter.catch(new NotFoundException('Owner not found'), buildHost(captured));

    expect(captured.statusCode).toBe(404);
    expect(captured.body).toMatchObject({ message: 'Owner not found' });
  });
});
