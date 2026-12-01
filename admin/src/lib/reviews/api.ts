import "server-only";

import { cookies } from "next/headers";
import type { z } from "zod";

import { backendFetch } from "@/lib/api/backend";
import { parseSuccess } from "@/lib/api/envelope";
import { sessionCookieNames } from "@/lib/auth/cookies";
import { serverEnv } from "@/lib/env";
import {
  isReviewId,
  reviewDetailSchema,
  reviewListPath,
  reviewPageSchema,
  type ReviewFilter,
} from "@/lib/reviews/types";

async function load<S extends z.ZodType>(path: string, schema: S): Promise<z.output<S> | null> {
  const token = (await cookies()).get(sessionCookieNames(serverEnv().secureCookies).access)?.value;
  const res = await backendFetch(path, { token });
  if (!res.ok) return null;
  return parseSuccess(schema, await res.json());
}

/** A page of reviews, or null when the API refuses or cannot be read. */
export function loadReviews(filter: ReviewFilter, cursor?: string) {
  return load(reviewListPath(filter, cursor), reviewPageSchema);
}

/** One review, or null when it is unknown or cannot be read. */
export async function loadReview(id: string) {
  if (!isReviewId(id)) return null;
  return load(`/api/v1/admin/reviews/${id}`, reviewDetailSchema);
}
