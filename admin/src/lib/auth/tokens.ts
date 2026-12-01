import "server-only";

import { cookies } from "next/headers";
import { z } from "zod";

import { sessionCookieNames, sessionCookieOptions } from "@/lib/auth/cookies";
import { serverEnv } from "@/lib/env";

/** Token pair as the API returns it at sign-in and refresh. */
export const tokenPairSchema = z.object({
  access_token: z.string().min(1),
  expires_in: z.number().int().positive(),
  refresh_token: z.string().min(1),
  refresh_expires_at: z.string(),
});

export type TokenPair = z.output<typeof tokenPairSchema>;

/** Seconds until an ISO time, at least one. */
export function secondsUntil(iso: string, now = Date.now()): number {
  const t = Date.parse(iso);
  return Number.isNaN(t) ? 1 : Math.max(1, Math.floor((t - now) / 1000));
}

/** Stores a session in httpOnly cookies (server actions and route handlers only). */
export async function storeSession(pair: TokenPair): Promise<void> {
  const env = serverEnv();
  const names = sessionCookieNames(env.secureCookies);
  const jar = await cookies();
  jar.set(names.access, pair.access_token, sessionCookieOptions(env.secureCookies, pair.expires_in));
  jar.set(
    names.refresh,
    pair.refresh_token,
    sessionCookieOptions(env.secureCookies, secondsUntil(pair.refresh_expires_at)),
  );
}

export async function clearSession(): Promise<void> {
  const names = sessionCookieNames(serverEnv().secureCookies);
  const jar = await cookies();
  jar.delete(names.access);
  jar.delete(names.refresh);
}
