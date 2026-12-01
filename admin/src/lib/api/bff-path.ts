const SEGMENT = /^[A-Za-z0-9._~-]+$/;

/**
 * Maps `/api/bff/<segments>` to the backend path `/api/v1/admin/<segments>`.
 *
 * Only the admin API surface is reachable through the BFF, and segments are
 * restricted to unreserved URL characters, so the proxy cannot be steered to
 * other hosts or paths. Returns null for anything invalid.
 */
export function toBackendAdminPath(segments: readonly string[], search = ""): string | null {
  if (segments.length === 0 || segments.length > 12) return null;
  for (const s of segments) {
    if (!SEGMENT.test(s) || s === "." || s === "..") return null;
  }
  if (search && !search.startsWith("?")) return null;
  return `/api/v1/admin/${segments.join("/")}${search}`;
}
