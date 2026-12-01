// Formatting for charts, used by the client-side line chart. Keep this module
// free of zod (and anything else heavy): everything it imports is shipped to
// the browser.

export type Interval = "day" | "week" | "month";

/**
 * Clean axis ticks from 0 to at least max: 4-6 steps of 1, 2, 2.5 or 5 times
 * a power of ten.
 */
export function niceTicks(max: number, target = 5): number[] {
  if (!(max > 0)) return [0, 1];
  const raw = max / target;
  const pow = 10 ** Math.floor(Math.log10(raw));
  const step = [1, 2, 2.5, 5, 10].map((m) => m * pow).find((s) => s >= raw) ?? 10 * pow;
  const top = Math.ceil(max / step) * step;
  const ticks: number[] = [];
  for (let v = 0; v <= top + step / 2; v += step) ticks.push(Math.round(v * 1e6) / 1e6);
  return ticks;
}

const compact = new Intl.NumberFormat("en-IN", { notation: "compact", maximumFractionDigits: 1 });
const whole = new Intl.NumberFormat("en-IN");

export type ValueFormat = "count" | "money" | "percent";

/** A value as text: counts in full under 10,000 then compact; paise as rupees; ratios as percent. */
export function formatValue(v: number | null, format: ValueFormat, short = false): string {
  if (v === null) return "—";
  if (format === "percent") return `${(v * 100).toFixed(short ? 0 : 1)}%`;
  const amount = format === "money" ? v / 100 : v;
  const text =
    Math.abs(amount) >= 10000 || (short && Math.abs(amount) >= 1000)
      ? compact.format(amount)
      : whole.format(Math.round(amount));
  return format === "money" ? `₹${text}` : text;
}

const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

/** A bucket's label: "18 Nov" for days and weeks, "Nov 2026" for months. */
export function bucketLabel(bucket: string, interval: Interval): string {
  const [y, m, d] = bucket.split("-").map(Number);
  const month = months[(m ?? 1) - 1] ?? "";
  if (interval === "month") return `${month} ${y}`;
  return `${d} ${month}`;
}
