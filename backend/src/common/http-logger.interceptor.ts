import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { Observable, tap } from 'rxjs';
import { currentRequestId } from './request-context';

/**
 * Emits one structured JSON access-log line per successful HTTP request
 * (method, path, status, duration, correlation id) straight to stdout, so a log
 * shipper can parse it. Errors are logged by the exception filter instead, which
 * has the real final status — keeping the two from disagreeing.
 */
@Injectable()
export class HttpLoggerInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (context.getType() !== 'http') return next.handle();
    const http = context.switchToHttp();
    const req = http.getRequest<Request>();
    const res = http.getResponse<Response>();
    const start = Date.now();
    return next.handle().pipe(
      tap(() => {
        process.stdout.write(
          JSON.stringify({
            type: 'http.access',
            level: 'info',
            time: new Date().toISOString(),
            requestId: currentRequestId(),
            method: req.method,
            path: req.originalUrl ?? req.url,
            status: res.statusCode,
            durationMs: Date.now() - start,
          }) + '\n',
        );
      }),
    );
  }
}
