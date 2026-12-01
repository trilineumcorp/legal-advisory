import { z } from "zod";

import type { Interval } from "./chart-format";

/**
 * The analytics report (GET /api/v1/admin/analytics) and helpers for the
 * analytics page: the date filter and chart scales.
 */

const n = z.number();
const maybeNumber = n
  .nullable()
  .optional()
  .transform((v) => v ?? null);

export const analyticsSchema = z.object({
  period: z.object({
    from: z.string(),
    to: z.string(),
    days: n,
    interval: z.enum(["day", "week", "month"]),
    timezone: z.string(),
  }),
  metrics: z.object({
    users: z.object({ total: n, new: n, active: n }),
    lawyers: z.object({
      total: n,
      approved: n,
      pending: n,
      suspended: n,
      new: n,
      approved_in_period: n,
    }),
    bookings: z.object({ total: n, completed: n, cancelled: n, cancellation_rate: maybeNumber }),
    money: z.object({ revenue: n, platform_fees: n, refunds: n, refund_count: n }),
    consultations: z.object({
      total: n,
      video: n,
      audio: n,
      chat: n,
      in_person: n,
      average_minutes: maybeNumber,
    }),
    rating: z.object({
      average: maybeNumber,
      reviews: n,
      all_time_average: maybeNumber,
      all_time_reviews: n,
    }),
  }),
  series: z.array(
    z.object({
      bucket: z.string(),
      new_users: n,
      active_users: n,
      bookings: n,
      completed: n,
      cancelled: n,
      cancellation_rate: maybeNumber,
      consultations: n,
      active_lawyers: n,
      revenue: n,
      platform_fees: n,
      refunds: n,
    }),
  ),
  categories: z.array(
    z.object({
      id: z.string(),
      name: z.string(),
      parent: z
        .string()
        .nullable()
        .optional()
        .transform((v) => v ?? null),
      bookings: n,
      completed: n,
      value: n,
    }),
  ),
  lawyer_activity: z.object({
    active: n,
    top: z.array(
      z.object({
        id: z.string(),
        name: z.string(),
        rating: maybeNumber,
        reviews: n,
        bookings: n,
        completed: n,
        cancelled: n,
        value: n,
      }),
    ),
  }),
  cancellations: z.object({ client: n, lawyer: n, admin: n, system: n }),
  generated_at: z.string(),
});
export type AnalyticsReport = z.output<typeof analyticsSchema>;

export type { Interval };

const DATE = /^\d{4}-\d{2}-\d{2}$/;

function iso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

/** Today's date in India time (the API's business day). */
export function todayInIndia(now: Date): string {
  return iso(new Date(now.getTime() + 5.5 * 3600 * 1000));
}

/** `date` moved by `days` (dates as YYYY-MM-DD, calendar arithmetic in UTC). */
export function addDays(date: string, days: number): string {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return iso(d);
}

export interface Preset {
  key: string;
  label: string;
  from: string;
  to: string;
}

/** The date presets of the filter row, ending today. */
export function presets(today: string): Preset[] {
  return [
    { key: "7d", label: "Last 7 days", from: addDays(today, -6), to: today },
    { key: "30d", label: "Last 30 days", from: addDays(today, -29), to: today },
    { key: "90d", label: "Last 90 days", from: addDays(today, -89), to: today },
    { key: "12m", label: "Last 12 months", from: addDays(today, -365), to: today },
    { key: "mtd", label: "Month to date", from: `${today.slice(0, 8)}01`, to: today },
  ];
}

/** The filter from untrusted search params; anything invalid is dropped and the API default applies. */
export function readFilter(params: Record<string, string | string[] | undefined>): {
  from: string;
  to: string;
  interval: Interval | "";
  query: string;
} {
  const pick = (name: string) => {
    const v = params[name];
    return ((Array.isArray(v) ? v[0] : v) ?? "").trim();
  };
  const from = DATE.test(pick("from")) ? pick("from") : "";
  const to = DATE.test(pick("to")) ? pick("to") : "";
  const iv = pick("interval");
  const interval: Interval | "" = iv === "day" || iv === "week" || iv === "month" ? iv : "";
  const q = new URLSearchParams();
  if (from) q.set("from", from);
  if (to) q.set("to", to);
  if (interval) q.set("interval", interval);
  return { from, to, interval, query: q.toString() };
}

// Chart formatting lives in a module without zod, so the client chart does
// not ship the schema library; re-exported here for server code and tests.
export { bucketLabel, formatValue, niceTicks, type ValueFormat } from "./chart-format";
