import Link from "next/link";
import type { ReactNode } from "react";

import { EmptyState } from "@/components/ui/empty-state";
import { ariaSort, listHref, toggleSort, type ListState } from "@/lib/console/list";

export interface Column {
  label: string;
  /** Sort key without direction; the header links to it when set. */
  sort?: string;
  className?: string;
}

export interface Row {
  key: string;
  cells: ReactNode[];
}

/** A server-rendered table whose sortable headers are links. */
export function DataTable({
  base,
  state,
  sorts,
  columns,
  rows,
  empty,
  caption,
}: {
  base: string;
  state: ListState;
  sorts: readonly string[];
  columns: Column[];
  rows: Row[];
  empty: { title: string; message: string };
  caption: string;
}) {
  if (rows.length === 0) return <EmptyState title={empty.title} message={empty.message} />;
  return (
    <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white">
      <table className="min-w-full divide-y divide-slate-200 text-sm">
        <caption className="sr-only">{caption}</caption>
        <thead className="bg-slate-50">
          <tr>
            {columns.map((c) => {
              const sort = c.sort ? ariaSort(state.sort, c.sort) : undefined;
              return (
                <th
                  key={c.label}
                  scope="col"
                  aria-sort={sort}
                  className={`px-4 py-2.5 text-left text-xs font-semibold tracking-wide text-slate-600 uppercase ${c.className ?? ""}`}
                >
                  {c.sort ? (
                    <Link
                      href={listHref(base, state, { sort: toggleSort(state.sort, c.sort, sorts) })}
                      className="inline-flex items-center gap-1 hover:text-slate-900"
                    >
                      {c.label}
                      <span aria-hidden="true">
                        {sort === "ascending" ? "▲" : sort === "descending" ? "▼" : "↕"}
                      </span>
                    </Link>
                  ) : (
                    c.label
                  )}
                </th>
              );
            })}
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100">
          {rows.map((r) => (
            <tr key={r.key} className="hover:bg-slate-50">
              {r.cells.map((cell, i) => (
                <td
                  key={columns[i]?.label ?? i}
                  className={`px-4 py-2.5 align-top ${columns[i]?.className ?? ""}`}
                >
                  {cell}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
