import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { currentRequestId } from './request-context';
import { captureException } from './sentry';

interface ErrorBody {
  statusCode: number;
  error: string;
  message: string | string[];
  requestId?: string;
  path: string;
  timestamp: string;
}

/**
 * Catches everything the app throws and returns one consistent JSON shape,
 * stamped with the request's correlation id. HttpExceptions keep their status
 * and message; anything else becomes a 500 with a generic message — internals
 * are logged (with a stack) and reported to Sentry, never leaked to the client.
 * 4xx are logged briefly; 5xx as errors. Registered globally in main.ts.
 */
@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const res = ctx.getResponse<Response>();
    const req = ctx.getRequest<Request>();
    const requestId = currentRequestId();

    const isHttp = exception instanceof HttpException;
    const status = isHttp
      ? exception.getStatus()
      : HttpStatus.INTERNAL_SERVER_ERROR;

    let error = 'Internal Server Error';
    let message: string | string[] = 'Something went wrong';
    if (isHttp) {
      const response = exception.getResponse();
      if (typeof response === 'string') {
        message = response;
        error = exception.name;
      } else {
        const r = response as { message?: string | string[]; error?: string };
        message = r.message ?? exception.message;
        error = r.error ?? exception.name;
      }
    }

    const logLine = {
      type: 'http.error',
      time: new Date().toISOString(),
      requestId,
      method: req.method,
      path: req.originalUrl ?? req.url,
      status,
      message:
        exception instanceof Error ? exception.message : String(exception),
    };

    if (status >= 500) {
      process.stderr.write(
        JSON.stringify({
          ...logLine,
          level: 'error',
          stack: exception instanceof Error ? exception.stack : undefined,
        }) + '\n',
      );
      captureException(exception, {
        requestId,
        method: req.method,
        path: req.originalUrl ?? req.url,
      });
    } else {
      process.stdout.write(
        JSON.stringify({ ...logLine, level: 'warn' }) + '\n',
      );
    }

    const body: ErrorBody = {
      statusCode: status,
      error,
      message,
      requestId,
      path: req.originalUrl ?? req.url,
      timestamp: logLine.time,
    };
    res.status(status).json(body);
  }
}
