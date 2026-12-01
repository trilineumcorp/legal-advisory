/**
 * Returns `target` only if it is a same-origin relative path; otherwise the
 * fallback. Prevents open redirects through `?next=` parameters.
 */
export function safeRedirectPath(target: string | null | undefined, fallback = "/dashboard"): string {
  if (!target) return fallback;
  if (!target.startsWith("/") || target.startsWith("//") || target.startsWith("/\\")) return fallback;
  if (/[\u0000-\u001f\\]/.test(target)) return fallback;
  try {
    const url = new URL(target, "http://internal.invalid");
    if (url.origin !== "http://internal.invalid") return fallback;
    return `${url.pathname}${url.search}`;
  } catch {
    return fallback;
  }
}

/**
 * CSRF defence for state-changing requests: the Origin header must match the
 * console's origin. Session cookies are also SameSite=Strict.
 *
 * `expectedOrigin` is the configured public origin (ADMIN_PUBLIC_URL). Behind
 * a TLS-terminating proxy such as Railway's edge, the URL the server sees can
 * differ from the one the browser used (http vs https, internal host), so the
 * configured origin is used whenever it is set; the request URL only in
 * development.
 */
export function isSameOrigin(
  originHeader: string | null,
  requestUrl: string,
  expectedOrigin?: string,
): boolean {
  if (!originHeader) return false;
  try {
    const expected = expectedOrigin ? new URL(expectedOrigin).origin : new URL(requestUrl).origin;
    return new URL(originHeader).origin === expected;
  } catch {
    return false;
  }
}
