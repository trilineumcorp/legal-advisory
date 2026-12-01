import { cookies } from "next/headers";
import type { NextRequest } from "next/server";

import { backendFetch } from "@/lib/api/backend";
import { errorResponse } from "@/lib/api/envelope";
import { toBackendAdminPath } from "@/lib/api/bff-path";
import { sessionCookieNames } from "@/lib/auth/cookies";
import { serverEnv } from "@/lib/env";
import { isSameOrigin } from "@/lib/security/redirect";

/**
 * Backend-for-frontend proxy: browser → /api/bff/<path> → API /api/v1/admin/<path>.
 *
 * The staff access token stays in an httpOnly cookie and is attached here,
 * server-side; src/proxy.ts renews it from the refresh cookie before the
 * request gets here. Changing requests must come from this origin (CSRF).
 */
const MAX_BODY_BYTES = 1 << 20;
const FORWARDED_REQUEST_HEADERS = ["content-type", "idempotency-key", "if-match", "x-request-id"];
const FORWARDED_RESPONSE_HEADERS = [
  "content-type",
  "etag",
  "x-request-id",
  "retry-after",
  "content-disposition",
];

async function forward(request: NextRequest, ctx: RouteContext<"/api/bff/[...path]">): Promise<Response> {
  const method = request.method as "GET" | "POST" | "PUT" | "PATCH" | "DELETE";

  if (
    method !== "GET" &&
    !isSameOrigin(request.headers.get("origin"), request.url, serverEnv().publicOrigin)
  ) {
    return errorResponse(403, "FORBIDDEN", "Cross-origin request rejected.");
  }

  const { path } = await ctx.params;
  const backendPath = toBackendAdminPath(path, request.nextUrl.search);
  if (!backendPath) return errorResponse(404, "NOT_FOUND", "Unknown API path.");

  const env = serverEnv();
  const token = (await cookies()).get(sessionCookieNames(env.secureCookies).access)?.value;
  if (!token) return errorResponse(401, "UNAUTHENTICATED", "Authentication is required.");

  let body: ArrayBuffer | null = null;
  if (method !== "GET" && method !== "DELETE") {
    const declared = Number(request.headers.get("content-length") ?? "0");
    if (declared > MAX_BODY_BYTES)
      return errorResponse(413, "PAYLOAD_TOO_LARGE", "Request body is too large.");
    body = await request.arrayBuffer();
    if (body.byteLength > MAX_BODY_BYTES)
      return errorResponse(413, "PAYLOAD_TOO_LARGE", "Request body is too large.");
  }

  const headers = new Headers();
  for (const name of FORWARDED_REQUEST_HEADERS) {
    const value = request.headers.get(name);
    if (value) headers.set(name, value);
  }

  let upstream: Response;
  try {
    upstream = await backendFetch(backendPath, { method, token, body, headers });
  } catch {
    return errorResponse(502, "UPSTREAM_UNAVAILABLE", "The API is unavailable. Try again shortly.");
  }

  const responseHeaders = new Headers({ "Cache-Control": "no-store" });
  for (const name of FORWARDED_RESPONSE_HEADERS) {
    const value = upstream.headers.get(name);
    if (value) responseHeaders.set(name, value);
  }
  return new Response(upstream.body, { status: upstream.status, headers: responseHeaders });
}

export const GET = forward;
export const POST = forward;
export const PUT = forward;
export const PATCH = forward;
export const DELETE = forward;
