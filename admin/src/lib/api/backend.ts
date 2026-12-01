import "server-only";

import { serverEnv } from "@/lib/env";

export interface BackendRequest {
  method?: "GET" | "POST" | "PUT" | "PATCH" | "DELETE";
  /** Staff access token; sent as a bearer token. */
  token?: string;
  body?: BodyInit | null;
  headers?: HeadersInit;
  requestId?: string;
}

/**
 * Calls the Go API from the admin server. `path` must be an absolute API path
 * such as `/api/v1/admin/me`. Responses are never cached: they are per-user and
 * may contain sensitive data.
 */
export async function backendFetch(path: string, req: BackendRequest = {}): Promise<Response> {
  if (!path.startsWith("/api/v1/") || path.includes("..") || path.includes("//")) {
    throw new Error("backendFetch: invalid API path");
  }
  const env = serverEnv();
  const headers = new Headers(req.headers);
  headers.set("Accept", "application/json");
  if (req.token) headers.set("Authorization", `Bearer ${req.token}`);
  if (req.requestId) headers.set("X-Request-Id", req.requestId);

  return fetch(`${env.API_BASE_URL}${path}`, {
    method: req.method ?? "GET",
    headers,
    body: req.body,
    cache: "no-store",
    redirect: "manual",
    signal: AbortSignal.timeout(env.API_TIMEOUT_MS),
  });
}
