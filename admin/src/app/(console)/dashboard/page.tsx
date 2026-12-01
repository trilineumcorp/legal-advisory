import type { Metadata } from "next";
import Link from "next/link";

import { ErrorState } from "@/components/console/error-state";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission, type Permission } from "@/lib/auth/permissions";
import { formatCount, formatDateTime, formatMoney } from "@/lib/console/format";
import { dashboardSchema } from "@/lib/console/schemas";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("dashboard").label };

function Card({
  label,
  value,
  caption,
  href,
  show,
}: {
  label: string;
  value: string;
  caption: string;
  href: string;
  show: boolean;
}) {
  const body = (
    <>
      <p className="text-sm text-slate-500">{label}</p>
      <p className="mt-2 text-2xl font-semibold tabular-nums">{value}</p>
      <p className="mt-1 text-xs text-slate-500">{caption}</p>
    </>
  );
  // Links only where the staff member may open the page.
  return show ? (
    <Link
      href={href}
      className="block rounded-xl border border-slate-200 bg-white p-5 hover:border-slate-400"
    >
      {body}
    </Link>
  ) : (
    <div className="rounded-xl border border-slate-200 bg-white p-5">{body}</div>
  );
}

export default async function DashboardPage() {
  const item = navItem("dashboard");
  const session = await requirePermission(item.permission);
  const res = await adminGet("/api/v1/admin/dashboard", dashboardSchema);
  const can = (p: Permission) => hasPermission(session, p);

  return (
    <>
      <PageHeader
        title={item.label}
        description={
          res.ok
            ? `Figures as of ${formatDateTime(res.data.generated_at)}. Days are in India time.`
            : item.description
        }
      />
      {res.ok ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
          <Card
            label="Total users"
            value={formatCount(res.data.total_users)}
            caption="Clients and lawyers"
            href="/users"
            show={can("user.read")}
          />
          <Card
            label="Total lawyers"
            value={formatCount(res.data.total_lawyers)}
            caption="All profiles"
            href="/lawyers"
            show={can("lawyer.read")}
          />
          <Card
            label="Pending verification"
            value={formatCount(res.data.pending_verifications)}
            caption="Submitted or under review"
            href="/verifications"
            show={can("lawyer.verify")}
          />
          <Card
            label="Today's bookings"
            value={formatCount(res.data.todays_bookings)}
            caption="Paid consultations starting today"
            href="/bookings?sort=start"
            show={can("booking.read")}
          />
          <Card
            label="Completed bookings"
            value={formatCount(res.data.completed_bookings)}
            caption="All time"
            href="/bookings?status=COMPLETED&sort=-created"
            show={can("booking.read")}
          />
          <Card
            label="Revenue"
            value={formatMoney(res.data.revenue_30_days)}
            caption={`Last 30 days, net of refunds · ${formatMoney(res.data.revenue_all_time)} all time`}
            href="/reports"
            show={can("report.read")}
          />
          <Card
            label="Refunds"
            value={formatMoney(res.data.refunds_30_days)}
            caption={`${formatCount(res.data.refund_count_30_days)} processed in the last 30 days`}
            href="/refunds"
            show={can("refund.read")}
          />
          <Card
            label="Open support tickets"
            value={formatCount(res.data.open_support_tickets)}
            caption="Open or waiting"
            href="/support?status=ALL_OPEN&sort=priority"
            show={can("support.read")}
          />
        </div>
      ) : (
        <ErrorState failure={res} retryHref="/dashboard" />
      )}
    </>
  );
}
