import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";

import { Badge } from "@/components/console/badge";
import { ErrorState } from "@/components/console/error-state";
import { Facts, Panel } from "@/components/console/facts";
import { PageHeader } from "@/components/layout/page-header";
import { adminGet } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { hasPermission } from "@/lib/auth/permissions";
import { isUuid } from "@/lib/console/action";
import { formatDateTime, formatMoney, humanize } from "@/lib/console/format";
import { bookingDetailSchema } from "@/lib/console/schemas";

export const metadata: Metadata = { title: "Booking" };

/** A booking and everything that happened to it. Read-only. */
export default async function BookingPage({ params }: { params: Promise<{ bookingId: string }> }) {
  const session = await requirePermission("booking.read");
  const { bookingId } = await params;
  if (!isUuid(bookingId)) notFound();
  const res = await adminGet(`/api/v1/admin/bookings/${bookingId}`, bookingDetailSchema);
  if (!res.ok && res.status === 404) notFound();
  if (!res.ok) return <ErrorState failure={res} retryHref={`/bookings/${bookingId}`} />;
  const { booking: b, history } = res.data;
  const link = (href: string, label: string, ok: boolean) =>
    ok ? (
      <Link href={href} className="text-brand-700 underline">
        {label}
      </Link>
    ) : (
      label
    );

  return (
    <>
      <PageHeader
        title={`Booking ${b.reference}`}
        description={b.service_title}
        actions={
          <Link href="/bookings" className="text-sm underline">
            Back to bookings
          </Link>
        }
      />
      <div className="space-y-6">
        <Facts
          items={[
            ["Status", <Badge key="s" value={b.status} />],
            ["Client", link(`/users/${b.client_id}`, b.client_name, hasPermission(session, "user.read"))],
            ["Lawyer", link(`/lawyers/${b.lawyer_id}`, b.lawyer_name, hasPermission(session, "lawyer.read"))],
            ["Starts", formatDateTime(b.start_at)],
            ["Ends", formatDateTime(b.end_at)],
            ["Mode", humanize(b.mode)],
            ["Total", formatMoney(b.total)],
            ["Refund", b.refund_amount > 0 ? formatMoney(b.refund_amount) : "—"],
            [
              "Payments",
              link(`/payments?booking_id=${b.id}`, "View payments", hasPermission(session, "payment.read")),
            ],
          ]}
        />
        <Panel title="History">
          <ol className="space-y-3 text-sm">
            {history.map((h, i) => (
              <li key={`${h.at}-${i}`} className="flex flex-wrap items-start gap-3">
                <span className="w-44 shrink-0 text-slate-500">{formatDateTime(h.at)}</span>
                <span>
                  {h.from ? <Badge value={h.from} /> : null} {h.from ? "→ " : ""}
                  <Badge value={h.to} /> <span className="text-slate-500">by {humanize(h.actor_type)}</span>
                  {h.reason ? <span className="block text-slate-600">{h.reason}</span> : null}
                </span>
              </li>
            ))}
          </ol>
        </Panel>
      </div>
    </>
  );
}
