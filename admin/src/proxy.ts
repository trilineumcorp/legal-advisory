import { NextResponse, type NextRequest } from "next/server";

import { ALL_ACCESS_COOKIE_NAMES, sessionCookieNames, sessionCookieOptions } from "@/lib/auth/cookies";
import { buildCsp, generateNonce } from "@/lib/security/csp";

const PUBLIC_PATHS = ["/login", "/forbidden"];

/** Renews the access token with the refresh token; null if the session is over. */
async function refresh(
  refreshToken: string,
): Promise<{ access: string; accessAge: number; refresh: string; refreshAge: number } | null> {
  const base = process.env.API_BASE_URL?.replace(/\/+$/, "");
  if (!base) return null;
  try {
    const res = await fetch(`${base}/api/v1/auth/refresh`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ refresh_token: refreshToken, device_id: "admin-console" }),
      cache: "no-store",
      redirect: "manual",
      signal: AbortSignal.timeout(5000),
    });
    if (!res.ok) return null;
    const body = (await res.json()) as { data?: Record<string, unknown> };
    const d = body.data ?? {};
    if (
      typeof d.access_token !== "string" ||
      typeof d.refresh_token !== "string" ||
      typeof d.expires_in !== "number"
    ) {
      return null;
    }
    const refreshAt = typeof d.refresh_expires_at === "string" ? Date.parse(d.refresh_expires_at) : NaN;
    return {
      access: d.access_token,
      accessAge: d.expires_in,
      refresh: d.refresh_token,
      refreshAge: Number.isNaN(refreshAt) ? 3600 : Math.max(1, Math.floor((refreshAt - Date.now()) / 1000)),
    };
  } catch {
    return null;
  }
}

/**
 * Runs before every page request:
 * 1. Generates a per-request CSP nonce (Next.js applies it to its scripts).
 * 2. Renews an expired access token from the refresh cookie, so pages and
 *    server actions always have one while the session lasts.
 * 3. Optimistic auth check: requests without a session cookie are sent to
 *    /login. This is only a fast path — real authorization happens on the
 *    server for every page, action and route handler (src/lib/auth/dal.ts),
 *    and the API checks every call again.
 */
export async function proxy(request: NextRequest) {
  const { pathname, search } = request.nextUrl;
  const isPublic = PUBLIC_PATHS.some((p) => pathname === p || pathname.startsWith(`${p}/`));
  const secure = process.env.APP_ENV !== undefined && process.env.APP_ENV !== "development";
  const names = sessionCookieNames(secure);
  const requestHeaders = new Headers(request.headers);
  let renewed: Awaited<ReturnType<typeof refresh>> = null;

  let hasSessionCookie = ALL_ACCESS_COOKIE_NAMES.some((name) => request.cookies.has(name));
  const refreshToken = request.cookies.get(names.refresh)?.value;
  if (!hasSessionCookie && refreshToken) {
    renewed = await refresh(refreshToken);
    if (renewed) {
      hasSessionCookie = true;
      // This request already sees the new token.
      request.cookies.set(names.access, renewed.access);
      request.cookies.set(names.refresh, renewed.refresh);
      requestHeaders.set("cookie", request.cookies.toString());
    }
  }

  if (!isPublic && !hasSessionCookie) {
    const login = new URL("/login", request.url);
    if (pathname !== "/") login.searchParams.set("next", `${pathname}${search}`);
    return NextResponse.redirect(login);
  }

  const nonce = generateNonce();
  const csp = buildCsp(nonce, { isDev: process.env.NODE_ENV === "development" });
  requestHeaders.set("x-nonce", nonce);
  requestHeaders.set("Content-Security-Policy", csp);

  const response = NextResponse.next({ request: { headers: requestHeaders } });
  if (renewed) {
    response.cookies.set(names.access, renewed.access, sessionCookieOptions(secure, renewed.accessAge));
    response.cookies.set(names.refresh, renewed.refresh, sessionCookieOptions(secure, renewed.refreshAge));
  }
  response.headers.set("Content-Security-Policy", csp);
  response.headers.set("Cache-Control", "no-store");
  return response;
}

export const config = {
  matcher: [
    {
      // Everything except API routes, static assets and the favicon.
      source: "/((?!api|_next/static|_next/image|favicon.ico).*)",
      missing: [
        { type: "header", key: "next-router-prefetch" },
        { type: "header", key: "purpose", value: "prefetch" },
      ],
    },
  ],
};
