import type { NextRequest } from "next/server";

import { accessToken } from "@/lib/api/admin";
import { backendFetch } from "@/lib/api/backend";
import { clearSession } from "@/lib/auth/tokens";
import { serverEnv } from "@/lib/env";
import { isSameOrigin } from "@/lib/security/redirect";

/**
 * Ends the session on the API (best effort) and clears the cookies, then
 * returns to the login page.
 */
export async function POST(request: NextRequest) {
  if (!isSameOrigin(request.headers.get("origin"), request.url, serverEnv().publicOrigin)) {
    return new Response(null, { status: 403 });
  }
  const token = await accessToken();
  if (token) {
    try {
      await backendFetch("/api/v1/auth/logout", { method: "POST", token });
    } catch {
      // The cookies go regardless; the session expires on its own.
    }
  }
  await clearSession();
  return new Response(null, {
    status: 303,
    headers: { Location: new URL("/login", request.url).toString(), "Cache-Control": "no-store" },
  });
}
