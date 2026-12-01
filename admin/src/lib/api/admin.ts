import "server-only";

import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import type { z } from "zod";

import { backendFetch } from "@/lib/api/backend";
import { parseError, parseSuccess } from "@/lib/api/envelope";
import { sessionCookieNames } from "@/lib/auth/cookies";
import { serverEnv } from "@/lib/env";

/**
 * Calls to the admin API from server components and server actions, with the
 * staff member's token from its httpOnly cookie. The API authorizes every
 * call; nothing here grants access.
 */

export type Failure = {
  ok: false;
  status: number;
  code: string;
  message: string;
  fields: Record<string, string>;
};
export type Result<T> = { ok: true; data: T } | Failure;

const unavailable: Failure = {
  ok: false,
  status: 502,
  code: "UPSTREAM_UNAVAILABLE",
  message: "The API is unavailable. Try again shortly.",
  fields: {},
};

export async function accessToken(): Promise<string | undefined> {
  return (await cookies()).get(sessionCookieNames(serverEnv().secureCookies).access)?.value;
}

async function failure(res: Response): Promise<Failure> {
  const err = parseError(await res.json().catch(() => null));
  const fields: Record<string, string> = {};
  const list = err?.details?.fields;
  if (Array.isArray(list)) {
    for (const f of list) {
      if (f && typeof f === "object" && typeof f.field === "string" && typeof f.message === "string") {
        fields[f.field] = f.message;
      }
    }
  }
  return {
    ok: false,
    status: res.status,
    code: err?.code ?? "HTTP_ERROR",
    message: err?.message ?? "Something went wrong. Try again.",
    fields,
  };
}

/**
 * Reads data for a page. A missing or expired session goes to the login page
 * and a refused permission to the forbidden page; other failures are returned
 * for the page to show.
 */
export async function adminGet<S extends z.ZodType>(path: string, schema: S): Promise<Result<z.output<S>>> {
  let res: Response;
  try {
    res = await backendFetch(path, { token: await accessToken() });
  } catch {
    return unavailable;
  }
  if (res.status === 401) redirect("/login");
  if (res.status === 403) redirect("/forbidden");
  if (!res.ok) return failure(res);
  const data = parseSuccess(schema, await res.json().catch(() => null));
  if (data === null) {
    return {
      ok: false,
      status: 502,
      code: "BAD_RESPONSE",
      message: "The API answered in an unexpected way.",
      fields: {},
    };
  }
  return { ok: true, data };
}

/** Calls the API from a server action. Failures, including 401 and 403, are returned to show. */
export async function adminSend(
  method: "GET" | "POST" | "PUT" | "PATCH" | "DELETE",
  path: string,
  body?: unknown,
): Promise<Result<unknown>> {
  let res: Response;
  try {
    res = await backendFetch(path, {
      method,
      token: await accessToken(),
      body: body === undefined ? null : JSON.stringify(body),
      headers: body === undefined ? undefined : { "Content-Type": "application/json" },
    });
  } catch {
    return unavailable;
  }
  if (!res.ok) return failure(res);
  const json: unknown = await res.json().catch(() => null);
  return { ok: true, data: json && typeof json === "object" && "data" in json ? json.data : null };
}
