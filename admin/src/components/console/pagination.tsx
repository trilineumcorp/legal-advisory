import Link from "next/link";

import { formatCount } from "@/lib/console/format";
import { listHref, pageCount, type ListState } from "@/lib/console/list";

const link = "rounded-md border border-slate-300 bg-white px-3 py-1.5 text-sm hover:bg-slate-100";
const disabled = "rounded-md border border-slate-200 px-3 py-1.5 text-sm text-slate-400";

export function Pagination({ base, state, total }: { base: string; state: ListState; total: number }) {
  const pages = pageCount(total, state.pageSize);
  const from = total === 0 ? 0 : (state.page - 1) * state.pageSize + 1;
  const to = Math.min(total, state.page * state.pageSize);
  return (
    <nav aria-label="Pagination" className="mt-4 flex flex-wrap items-center justify-between gap-3 text-sm">
      <p className="text-slate-600">
        {formatCount(from)}–{formatCount(to)} of {formatCount(total)}
      </p>
      <div className="flex items-center gap-2">
        {state.page > 1 ? (
          <Link href={listHref(base, state, { page: state.page - 1 })} className={link} rel="prev">
            Previous
          </Link>
        ) : (
          <span className={disabled}>Previous</span>
        )}
        <span className="px-2 text-slate-600">
          Page {formatCount(Math.min(state.page, pages))} of {formatCount(pages)}
        </span>
        {state.page < pages ? (
          <Link href={listHref(base, state, { page: state.page + 1 })} className={link} rel="next">
            Next
          </Link>
        ) : (
          <span className={disabled}>Next</span>
        )}
      </div>
    </nav>
  );
}
