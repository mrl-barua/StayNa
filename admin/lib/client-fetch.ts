// Browser-side fetch helper shared by the mutation dialogs and hooks so the
// whole app handles errors the same way: JSON parsing, the API's
// string-or-string[] `message` extraction, network failures, and a hard
// redirect to /login on 401 (the httpOnly session is gone — nothing client-side
// can recover it).

export type ClientFetchResult<T> =
  | { ok: true; status: number; data: T }
  | { ok: false; status: number; data: unknown; message: string };

/** Pull a human-readable message out of an API error body. */
export function extractMessage(data: unknown, fallback: string): string {
  const m = (data as { message?: string | string[] } | null)?.message;
  return Array.isArray(m) ? m.join(" ") : (m ?? fallback);
}

/**
 * fetch + JSON + error-message extraction + on-401 redirect. Never throws:
 * network failures come back as `{ ok: false, status: 0 }` with a friendly
 * message. On 401 it navigates to /login and returns a non-ok result (the
 * page is being torn down anyway).
 */
export async function clientFetch<T = unknown>(
  input: string,
  init?: RequestInit,
  fallbackMessage = "Request failed.",
): Promise<ClientFetchResult<T>> {
  let res: Response;
  try {
    res = await fetch(input, init);
  } catch {
    return {
      ok: false,
      status: 0,
      data: null,
      message: "Cannot reach the server. Please try again.",
    };
  }
  const data: unknown = await res.json().catch(() => null);
  if (res.status === 401) {
    window.location.href = "/login";
    return {
      ok: false,
      status: 401,
      data,
      message: "Your session has expired. Redirecting to login…",
    };
  }
  if (!res.ok) {
    return {
      ok: false,
      status: res.status,
      data,
      message: extractMessage(data, fallbackMessage),
    };
  }
  return { ok: true, status: res.status, data: data as T };
}
