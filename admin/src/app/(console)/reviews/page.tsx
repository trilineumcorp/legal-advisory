import type { Metadata } from "next";
import Link from "next/link";

import { PageHeader } from "@/components/layout/page-header";
import { EmptyState } from "@/components/ui/empty-state";
import { requirePermission } from "@/lib/auth/dal";
import { navItem } from "@/lib/navigation";
import { loadReviews } from "@/lib/reviews/api";
import { REVIEW_FILTERS, reviewFilter, reviewStatusLabel } from "@/lib/reviews/types";

export const metadata: Metadata = { title: navItem("reviews").label };

export default async function Page({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const item = navItem("reviews");
  await requirePermission(item.permission);
  const query = await searchParams;
  const filter = reviewFilter(query.status);
  const cursor = typeof query.cursor === "string" ? query.cursor : undefined;
  const page = await loadReviews(filter, cursor);

  return (
    <>
      <PageHeader title={item.label} description={item.description} />
      <nav aria-label="Filter reviews" className="mb-6 flex flex-wrap gap-2">
        {REVIEW_FILTERS.map((f) => (
          <Link
            key={f.key}
            href={`/reviews?status=${f.key}`}
            aria-current={f.key === filter ? "page" : undefined}
            className={`rounded-full border px-3 py-1 text-sm ${
              f.key === filter ? "border-slate-900 bg-slate-900 text-white" : "border-slate-300 bg-white"
            }`}
          >
            {f.label}
          </Link>
        ))}
      </nav>
      {!page ? (
        <EmptyState title="Reviews could not be loaded" message="Refresh the page to try again." />
      ) : page.items.length === 0 ? (
        <EmptyState title="Nothing here" message="No reviews match this filter." />
      ) : (
        <ul className="space-y-3">
          {page.items.map((r) => (
            <li key={r.id}>
              <Link
                href={`/reviews/${r.id}`}
                className="block rounded-xl border border-slate-200 bg-white p-4 hover:border-slate-400"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <p className="text-sm font-medium">
                    {r.rating}/5 for {r.lawyer_name}
                  </p>
                  <p className="text-xs text-slate-500">
                    {reviewStatusLabel(r.status)}
                    {r.open_reports > 0 ? ` · ${r.open_reports} open report(s)` : ""}
                  </p>
                </div>
                {r.comment ? <p className="mt-2 line-clamp-2 text-sm text-slate-700">{r.comment}</p> : null}
                <p className="mt-2 text-xs text-slate-500">
                  {r.booking_reference} · by {r.client_name}
                </p>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {page?.next_cursor ? (
        <div className="mt-6 text-center">
          <Link
            href={`/reviews?status=${filter}&cursor=${encodeURIComponent(page.next_cursor)}`}
            className="text-sm underline"
          >
            Next page
          </Link>
        </div>
      ) : null}
    </>
  );
}
