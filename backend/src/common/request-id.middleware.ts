import { randomUUID } from 'node:crypto';
import { NextFunction, Request, Response } from 'express';
import { requestContext } from './request-context';

const HEADER = 'x-request-id';

/**
 * Express middleware: give every request a correlation id — honoring an inbound
 * `X-Request-Id` from the trusted proxy, otherwise generating one — echo it on
 * the response, and run the rest of the request inside an AsyncLocalStorage
 * scope so logs and error responses can include it. Wire via `app.use(requestId)`.
 */
export function requestId(
  req: Request,
  res: Response,
  next: NextFunction,
): void {
  const inbound = req.headers[HEADER];
  const id =
    (Array.isArray(inbound) ? inbound[0] : inbound)?.trim() || randomUUID();
  res.setHeader('X-Request-Id', id);
  requestContext.run({ requestId: id }, () => next());
}
