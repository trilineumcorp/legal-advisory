// Used by the client-side moderation form: keep it free of zod.

/** A short, client-side check of a moderation reason; the API has the final say. */
export function reasonError(reason: string): string | null {
  const n = reason.trim().length;
  if (n < 5) return "Give a reason of at least 5 characters.";
  if (n > 1000) return "Keep the reason under 1000 characters.";
  return null;
}
