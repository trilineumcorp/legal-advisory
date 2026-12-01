/**
 * The message of an API error envelope ({ success: false, error: { message } }),
 * or null. For client components: unlike envelope.parseError it does not
 * need zod, which would otherwise ship to the browser.
 */
export function errorMessage(body: unknown): string | null {
  if (typeof body !== "object" || body === null) return null;
  const { success, error } = body as { success?: unknown; error?: unknown };
  if (success !== false || typeof error !== "object" || error === null) return null;
  const message = (error as { message?: unknown }).message;
  return typeof message === "string" ? message : null;
}
