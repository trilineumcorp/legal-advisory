/**
 * Session cookie names. Tokens are only ever stored in httpOnly cookies set by
 * this server; browser JavaScript never sees them (docs/ARCHITECTURE.md §6.3).
 * The `__Host-` prefix (Secure, Path=/, no Domain) is used wherever HTTPS is.
 */
export function sessionCookieNames(secure: boolean) {
  const prefix = secure ? "__Host-" : "";
  return {
    access: `${prefix}la_admin_at`,
    refresh: `${prefix}la_admin_rt`,
  } as const;
}

/** Cookie names usable without loading server env (proxy, optimistic checks). */
export const ALL_ACCESS_COOKIE_NAMES = [
  sessionCookieNames(true).access,
  sessionCookieNames(false).access,
] as const;

export function sessionCookieOptions(secure: boolean, maxAgeSeconds: number) {
  return {
    httpOnly: true,
    secure,
    sameSite: "strict" as const,
    path: "/",
    maxAge: maxAgeSeconds,
  };
}
