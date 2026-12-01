import "server-only";

import { z } from "zod";

/**
 * Server-side environment. Validated lazily on first use so that `next build`
 * does not need runtime values. Nothing here is exposed to the browser: there
 * are deliberately no NEXT_PUBLIC_* variables in the admin console.
 */

/** Railway's private network: traffic between services is encrypted (WireGuard). */
function isRailwayPrivate(url: string): boolean {
  try {
    return new URL(url).hostname.toLowerCase().endsWith(".railway.internal");
  } catch {
    return false;
  }
}

const schema = z
  .object({
    APP_ENV: z.enum(["development", "staging", "production"]).default("development"),
    /**
     * Backend origin without the /v1 prefix, e.g. https://api.example.com, or
     * on Railway the private address http://<backend>.railway.internal:<port>.
     */
    API_BASE_URL: z.url(),
    /** Timeout for calls from the admin server to the backend API. */
    API_TIMEOUT_MS: z.coerce.number().int().positive().max(60_000).default(10_000),
    /**
     * The console's own public origin, e.g. https://admin.example.com. Writes
     * are accepted only from this origin (CSRF defence), independent of how
     * the platform's proxy rewrites the request URL. Required outside
     * development.
     */
    ADMIN_PUBLIC_URL: z.url().optional(),
  })
  .superRefine((env, ctx) => {
    if (env.APP_ENV === "development") return;
    if (!env.API_BASE_URL.startsWith("https://") && !isRailwayPrivate(env.API_BASE_URL)) {
      ctx.addIssue({
        code: "custom",
        path: ["API_BASE_URL"],
        message: "must use https outside development (or Railway's private network, *.railway.internal)",
      });
    }
    if (!env.ADMIN_PUBLIC_URL) {
      ctx.addIssue({
        code: "custom",
        path: ["ADMIN_PUBLIC_URL"],
        message: "is required outside development",
      });
    } else {
      const u = new URL(env.ADMIN_PUBLIC_URL);
      if (
        u.protocol !== "https:" ||
        u.username ||
        u.password ||
        (u.pathname !== "/" && u.pathname !== "") ||
        u.search
      ) {
        ctx.addIssue({
          code: "custom",
          path: ["ADMIN_PUBLIC_URL"],
          message: "must be an https origin such as https://admin.example.com",
        });
      }
    }
  });

export type ServerEnv = Omit<z.infer<typeof schema>, "ADMIN_PUBLIC_URL"> & {
  /** The console's public origin (scheme://host[:port]), when configured. */
  publicOrigin: string | undefined;
  isProduction: boolean;
  secureCookies: boolean;
};

/** Parses and validates an environment; exported for tests. */
export function parseServerEnv(source: Record<string, string | undefined>): ServerEnv {
  const parsed = schema.safeParse(source);
  if (!parsed.success) {
    const fields = parsed.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ");
    throw new Error(`Invalid admin environment configuration: ${fields}`);
  }
  const { ADMIN_PUBLIC_URL, ...env } = parsed.data;
  return {
    ...env,
    API_BASE_URL: env.API_BASE_URL.replace(/\/+$/, ""),
    publicOrigin: ADMIN_PUBLIC_URL ? new URL(ADMIN_PUBLIC_URL).origin : undefined,
    isProduction: env.APP_ENV === "production",
    secureCookies: env.APP_ENV !== "development",
  };
}

let cached: ServerEnv | undefined;

export function serverEnv(): ServerEnv {
  cached ??= parseServerEnv(process.env);
  return cached;
}
