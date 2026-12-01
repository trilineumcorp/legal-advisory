import type { NextRequest } from "next/server";

import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { reportCsv, reportQuery } from "@/lib/console/report";
import { reportSchema } from "@/lib/console/schemas";

/**
 * The period summary as a CSV download. The API checks report.read again; the
 * file holds totals only, no personal data.
 */
export async function GET(request: NextRequest) {
  await requirePermission("report.read");
  const { qs } = reportQuery(Object.fromEntries(request.nextUrl.searchParams));
  const res = await adminGet(`/api/v1/admin/reports/summary${qs ? `?${qs}` : ""}`, reportSchema);
  if (!res.ok) {
    return new Response(res.message, {
      status: res.status === 422 ? 400 : 502,
      headers: { "Cache-Control": "no-store" },
    });
  }
  return new Response(reportCsv(res.data), {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="summary-${res.data.from}-to-${res.data.to}.csv"`,
      "Cache-Control": "no-store",
    },
  });
}
