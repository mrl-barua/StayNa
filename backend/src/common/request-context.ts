import { AsyncLocalStorage } from 'node:async_hooks';

export interface RequestContext {
  /** Correlation id for the in-flight request (echoed as X-Request-Id). */
  requestId: string;
}

/**
 * Per-request store so the access-log interceptor and the exception filter can
 * stamp the correlation id without threading it through every function call.
 * Populated by {@link requestId} (the request-id middleware) at the edge.
 */
export const requestContext = new AsyncLocalStorage<RequestContext>();

/** The current request's correlation id, or undefined outside a request (crons). */
export function currentRequestId(): string | undefined {
  return requestContext.getStore()?.requestId;
}
