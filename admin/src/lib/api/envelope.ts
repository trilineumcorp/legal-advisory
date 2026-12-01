import { z } from "zod";

/**
 * The API's response envelope (backend/api/openapi.yaml):
 *   success: { success: true,  data: T, message?: string }
 *   error:   { success: false, error: { code, message, details } }
 */
export interface ApiErrorBody {
  code: string;
  message: string;
  details: Record<string, unknown>;
}

export interface ErrorEnvelope {
  success: false;
  error: ApiErrorBody;
}

export interface SuccessEnvelope<T> {
  success: true;
  data: T;
  message?: string;
}

/** Builds an error envelope (used by the BFF for errors it generates itself). */
export function errorEnvelope(
  code: string,
  message: string,
  details: Record<string, unknown> = {},
): ErrorEnvelope {
  return { success: false, error: { code, message, details } };
}

/** JSON Response carrying an error envelope. */
export function errorResponse(status: number, code: string, message: string): Response {
  return Response.json(errorEnvelope(code, message), {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

/**
 * Validates a success envelope and returns its data, or null when the body
 * is not a success envelope or the data does not match the schema.
 */
export function parseSuccess<S extends z.ZodType>(schema: S, body: unknown): z.output<S> | null {
  const envelope = z.object({ success: z.literal(true), data: z.unknown() }).safeParse(body);
  if (!envelope.success) return null;
  const data = schema.safeParse(envelope.data.data);
  return data.success ? data.data : null;
}

/** Returns the error object of an error envelope, or null. */
export function parseError(body: unknown): ApiErrorBody | null {
  const parsed = z
    .object({
      success: z.literal(false),
      error: z.object({
        code: z.string(),
        message: z.string(),
        details: z.record(z.string(), z.unknown()).default({}),
      }),
    })
    .safeParse(body);
  return parsed.success ? parsed.data.error : null;
}
