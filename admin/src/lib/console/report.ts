import type { Report } from "./schemas";

const DATE = /^\d{4}-\d{2}-\d{2}$/;

/** The report period from search params; invalid dates are dropped and the API applies its default. */
export function reportQuery(params: Record<string, string | string[] | undefined>): {
  from: string;
  to: string;
  qs: string;
} {
  const pick = (name: string) => {
    const v = params[name];
    const s = (Array.isArray(v) ? v[0] : v) ?? "";
    return DATE.test(s) ? s : "";
  };
  const from = pick("from");
  const to = pick("to");
  const q = new URLSearchParams();
  if (from) q.set("from", from);
  if (to) q.set("to", to);
  return { from, to, qs: q.toString() };
}

/** Paise as rupees with two decimals, for spreadsheets. */
function rupees(paise: number): string {
  const sign = paise < 0 ? "-" : "";
  const abs = Math.abs(paise);
  return `${sign}${Math.trunc(abs / 100)}.${String(abs % 100).padStart(2, "0")}`;
}

/**
 * Quotes a CSV cell. Cells that a spreadsheet would read as a formula are
 * prefixed with an apostrophe.
 */
export function csvCell(value: string | number): string {
  let s = String(value);
  if (typeof value === "string" && /^[=+\-@\t\r]/.test(s)) s = `'${s}`;
  return /[",\r\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
}

/** The report as CSV: one metric per row. Money is in rupees. */
export function reportCsv(r: Report): string {
  const rows: [string, string | number][] = [
    ["period_from", r.from],
    ["period_to", r.to],
    ["new_accounts", r.new_users],
    ["gross_booking_value_inr", rupees(r.gmv)],
    ["platform_revenue_inr", rupees(r.revenue)],
    ["refunds_inr", rupees(r.refunds)],
    ["refund_count", r.refund_count],
    ["paid_out_to_lawyers_inr", rupees(r.paid_out)],
    ...Object.entries(r.bookings_by_status)
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([status, n]): [string, number] => [`bookings_${status.toLowerCase()}`, n]),
  ];
  return ["metric,value", ...rows.map(([k, v]) => `${csvCell(k)},${csvCell(v)}`)].join("\r\n") + "\r\n";
}
