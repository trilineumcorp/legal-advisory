import "server-only";

import { refresh } from "next/cache";

import type { Result } from "@/lib/api/admin";

/** What a console action returns to its form. */
export type ActionState = {
  ok?: boolean;
  error?: string;
  fields?: Record<string, string>;
  message?: string;
  data?: unknown;
};

/** Turns an API result into form state, refreshing the page after a change. */
export function settle(res: Result<unknown>, message: string): ActionState {
  if (!res.ok) return { ok: false, error: res.message, fields: res.fields };
  refresh();
  return { ok: true, message, data: res.data };
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Whether a value is a UUID, so it can be put in an API path. */
export function isUuid(value: string): boolean {
  return UUID.test(value);
}

export const badId: ActionState = { ok: false, error: "This record could not be found." };

/** A text field of a submitted form ("" when absent or not text). */
export function field(form: FormData, name: string): string {
  const v = form.get(name);
  return typeof v === "string" ? v.trim() : "";
}

/** Like field, but untrimmed (passwords). */
export function rawField(form: FormData, name: string): string {
  const v = form.get(name);
  return typeof v === "string" ? v : "";
}
