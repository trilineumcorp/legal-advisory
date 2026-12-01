import type { Metadata } from "next";
import Link from "next/link";
import type { ReactNode } from "react";

import { BarList, SegmentedBar } from "@/components/charts/bar-list";
import { LineChart } from "@/components/charts/line-chart";
import { ErrorState } from "@/components/console/error-state";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import {
  addDays,
  analyticsSchema,
  formatValue,
  presets,
  readFilter,
  todayInIndia,
  type AnalyticsReport,
} from "@/lib/console/analytics";
import { formatCount, formatDate, formatDateTime, formatMoney } from "@/lib/console/format";
import type { SearchParams } from "@/lib/console/list";
import { navItem } from "@/lib/navigation";

import { FilterFrame } from "./filter-frame";

export const metadata: Metadata = { title: navItem("analytics").label };

/** Today in India, for the date presets (read once per request). */
function today(): string {
  return todayInIndia(new Date());
}

function Card({
  title,
  description,
  children,
  wide,
}: {
  title: string;
  description?: string;
  children: ReactNode;
  wide?: boolean;
}) {
  return (
    <section className={`rounded-xl border border-slate-200 bg-white p-5 ${wide ? "lg:col-span-2" : ""}`}>
      <h2 className="text-sm font-semibold text-slate-900">{title}</h2>
      {description ? <p className="mt-0.5 text-xs text-slate-500">{description}</p> : null}
      <div className="mt-4">{children}</div>
    </section>
  );
}

/** A stat tile: label, value (proportional figures) and supporting lines. */
function Tile({ label, value, lines }: { label: string; value: string; lines: [string, string][] }) {
  return (
    <div className="rounded-xl border border-slate-200 bg-white p-5">
      <p className="text-sm text-slate-500">{label}</p>
      <p className="mt-1 text-3xl font-semibold text-slate-900">{value}</p>
      <dl className="mt-3 space-y-1 text-xs">
        {lines.map(([k, v]) => (
          <div key={k} className="flex justify-between gap-2">
            <dt className="text-slate-500">{k}</dt>
            <dd className="font-medium text-slate-800 tabular-nums">{v}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}

function Tiles({ r }: { r: AnalyticsReport }) {
  const m = r.metrics;
  const pct = (v: number | null) => formatValue(v, "percent");
  return (
    <div className="mb-6 grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
      <Tile
        label="Users"
        value={formatCount(m.users.total)}
        lines={[
          ["New in period", formatCount(m.users.new)],
          ["Active in period", formatCount(m.users.active)],
        ]}
      />
      <Tile
        label="Lawyers"
        value={formatCount(m.lawyers.total)}
        lines={[
          ["Approved", formatCount(m.lawyers.approved)],
          ["Pending verification", formatCount(m.lawyers.pending)],
          ["Approved in period", formatCount(m.lawyers.approved_in_period)],
        ]}
      />
      <Tile
        label="Bookings"
        value={formatCount(m.bookings.total)}
        lines={[
          ["Completed", formatCount(m.bookings.completed)],
          ["Cancelled", formatCount(m.bookings.cancelled)],
          ["Cancellation rate", pct(m.bookings.cancellation_rate)],
        ]}
      />
      <Tile
        label="Revenue"
        value={formatMoney(m.money.revenue)}
        lines={[
          ["Platform fees", formatMoney(m.money.platform_fees)],
          ["Refunds", `${formatMoney(m.money.refunds)} (${formatCount(m.money.refund_count)})`],
        ]}
      />
      <Tile
        label="Consultations"
        value={formatCount(m.consultations.total)}
        lines={[
          [
            "Video · audio · chat · in person",
            `${m.consultations.video} · ${m.consultations.audio} · ${m.consultations.chat} · ${m.consultations.in_person}`,
          ],
          [
            "Average call",
            m.consultations.average_minutes === null
              ? "—"
              : `${m.consultations.average_minutes.toFixed(0)} min`,
          ],
        ]}
      />
      <Tile
        label="Average rating"
        value={m.rating.average === null ? "—" : `${m.rating.average.toFixed(2)} / 5`}
        lines={[
          ["Reviews in period", formatCount(m.rating.reviews)],
          [
            "All time",
            m.rating.all_time_average === null
              ? "—"
              : `${m.rating.all_time_average.toFixed(2)} from ${formatCount(m.rating.all_time_reviews)}`,
          ],
        ]}
      />
    </div>
  );
}

function Charts({ r, canOpenLawyers }: { r: AnalyticsReport; canOpenLawyers: boolean }) {
  const iv = r.period.interval;
  const pts = (pick: (p: AnalyticsReport["series"][number]) => Record<string, number | null>) =>
    r.series.map((p) => ({ bucket: p.bucket, values: pick(p) }));
  const c = r.cancellations;
  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
      <Card
        title="Bookings over time"
        description="Bookings paid, consultations completed, and paid bookings cancelled or rejected."
      >
        <LineChart
          title="Bookings over time"
          interval={iv}
          format="count"
          series={[
            { key: "bookings", label: "Paid bookings", slot: 1 },
            { key: "completed", label: "Completed", slot: 2 },
            { key: "cancelled", label: "Cancelled", slot: 3 },
          ]}
          points={pts((p) => ({ bookings: p.bookings, completed: p.completed, cancelled: p.cancelled }))}
        />
      </Card>
      <Card
        title="Revenue over time"
        description="Client payments captured, the platform's fees, and refunds paid."
      >
        <LineChart
          title="Revenue over time"
          interval={iv}
          format="money"
          series={[
            { key: "revenue", label: "Revenue", slot: 1 },
            { key: "fees", label: "Platform fees", slot: 2 },
            { key: "refunds", label: "Refunds", slot: 3 },
          ]}
          points={pts((p) => ({ revenue: p.revenue, fees: p.platform_fees, refunds: p.refunds }))}
        />
      </Card>
      <Card title="Popular legal categories" description="Top 10 by bookings paid in the period.">
        {r.categories.length === 0 ? (
          <p className="text-sm text-slate-500">No bookings in this period.</p>
        ) : (
          <BarList
            caption="Bookings by legal category"
            items={r.categories.map((cat) => ({
              key: cat.id,
              label: cat.name,
              sublabel: cat.parent,
              value: cat.bookings,
              display: formatCount(cat.bookings),
              details: [
                `${formatCount(cat.bookings)} bookings`,
                `${formatCount(cat.completed)} completed`,
                `${formatMoney(cat.value)} booked`,
                `${Math.round((cat.bookings / Math.max(1, r.metrics.bookings.total)) * 100)}% of all bookings`,
              ],
            }))}
          />
        )}
      </Card>
      <Card
        title="Cancellation rate"
        description="Of the paid bookings that ended in each period, the share cancelled or rejected instead of completed."
      >
        <LineChart
          title="Cancellation rate"
          interval={iv}
          format="percent"
          height={180}
          series={[{ key: "rate", label: "Cancellation rate", slot: 1 }]}
          points={pts((p) => ({ rate: p.cancellation_rate }))}
        />
        <h3 className="mt-5 mb-2 text-xs font-medium text-slate-500">Who cancelled</h3>
        <SegmentedBar
          caption="Cancellations by who cancelled"
          parts={[
            { key: "client", label: "Client", value: c.client, slot: 1 },
            { key: "lawyer", label: "Lawyer (incl. rejections)", value: c.lawyer, slot: 2 },
            { key: "admin", label: "Staff", value: c.admin, slot: 3 },
            { key: "system", label: "System", value: c.system, slot: 4 },
          ]}
        />
      </Card>
      <Card
        wide
        title="Lawyer activity"
        description={`Lawyers who completed at least one consultation: ${formatCount(r.lawyer_activity.active)} in the period.`}
      >
        <LineChart
          title="Active lawyers"
          interval={iv}
          format="count"
          height={180}
          series={[{ key: "active", label: "Active lawyers", slot: 1 }]}
          points={pts((p) => ({ active: p.active_lawyers }))}
        />
        <h3 className="mt-6 mb-2 text-xs font-medium text-slate-500">Most active lawyers</h3>
        {r.lawyer_activity.top.length === 0 ? (
          <p className="text-sm text-slate-500">No lawyer activity in this period.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full text-sm">
              <caption className="sr-only">Most active lawyers</caption>
              <thead>
                <tr className="text-left text-xs text-slate-500">
                  <th scope="col" className="py-2 pr-4 font-medium">
                    Lawyer
                  </th>
                  <th scope="col" className="py-2 pr-4 text-right font-medium">
                    Completed
                  </th>
                  <th scope="col" className="py-2 pr-4 text-right font-medium">
                    Bookings
                  </th>
                  <th scope="col" className="py-2 pr-4 text-right font-medium">
                    Cancelled
                  </th>
                  <th scope="col" className="py-2 pr-4 text-right font-medium">
                    Booked value
                  </th>
                  <th scope="col" className="py-2 text-right font-medium">
                    Rating
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 tabular-nums">
                {r.lawyer_activity.top.map((l) => (
                  <tr key={l.id}>
                    <th scope="row" className="py-2 pr-4 text-left font-normal">
                      {canOpenLawyers ? (
                        <Link href={`/lawyers/${l.id}`} className="text-brand-700 hover:underline">
                          {l.name}
                        </Link>
                      ) : (
                        l.name
                      )}
                    </th>
                    <td className="py-2 pr-4 text-right">{formatCount(l.completed)}</td>
                    <td className="py-2 pr-4 text-right">{formatCount(l.bookings)}</td>
                    <td className="py-2 pr-4 text-right">{formatCount(l.cancelled)}</td>
                    <td className="py-2 pr-4 text-right">{formatMoney(l.value)}</td>
                    <td className="py-2 text-right">
                      {l.rating === null ? "—" : `${l.rating.toFixed(2)} (${formatCount(l.reviews)})`}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
}

/**
 * Platform analytics for a period. All figures come from one API call,
 * aggregated in the database; the filter row scopes everything below it.
 */
export default async function AnalyticsPage({ searchParams }: { searchParams: Promise<SearchParams> }) {
  const item = navItem("analytics");
  const session = await requirePermission(item.permission);
  const filter = readFilter(await searchParams);
  const res = await adminGet(
    `/api/v1/admin/analytics${filter.query ? `?${filter.query}` : ""}`,
    analyticsSchema,
  );
  const day = today();
  const from = res.ok ? res.data.period.from : filter.from || addDays(day, -29);
  const to = res.ok ? res.data.period.to : filter.to || day;
  const interval = res.ok ? res.data.period.interval : filter.interval || "day";

  return (
    <>
      <PageHeader
        title={item.label}
        description={
          res.ok
            ? `${formatDate(from)} – ${formatDate(to)} (${res.data.period.days} days, India time). Updated ${formatDateTime(res.data.generated_at)}.`
            : item.description
        }
      />
      <FilterFrame presets={presets(day)} from={from} to={to} interval={interval}>
        {res.ok ? (
          <>
            <Tiles r={res.data} />
            <Charts r={res.data} canOpenLawyers={hasPermission(session, "lawyer.read")} />
            <p className="mt-6 text-xs text-slate-500">
              Bookings count when paid; completions and cancellations when they happen. Revenue and fees come
              from the ledger; money is in rupees. Lawyer status counts are current. Periods are at most 366
              days.
            </p>
          </>
        ) : (
          <ErrorState failure={res} retryHref="/analytics" />
        )}
      </FilterFrame>
    </>
  );
}
