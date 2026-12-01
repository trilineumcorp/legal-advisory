import Link from "next/link";

import type { ListState } from "@/lib/console/list";

export interface FilterSelect {
  name: string;
  label: string;
  options: { value: string; label: string }[];
}

const control =
  "rounded-md border border-slate-300 bg-white px-3 py-1.5 text-sm focus:border-brand-600 focus:ring-2 focus:ring-brand-100 focus:outline-none";

/**
 * Search and filters as a plain GET form: works without JavaScript and keeps
 * the view in the URL.
 */
export function ListToolbar({
  base,
  state,
  search,
  filters = [],
  dates = [],
  text = [],
}: {
  base: string;
  state: ListState;
  search?: string;
  filters?: FilterSelect[];
  dates?: { name: string; label: string }[];
  text?: { name: string; label: string; placeholder?: string }[];
}) {
  const active = state.q !== "" || Object.keys(state.filters).length > 0;
  return (
    <form method="get" action={base} role="search" className="mb-4 flex flex-wrap items-end gap-3">
      <input type="hidden" name="sort" value={state.sort} />
      {state.pageSize !== 25 ? <input type="hidden" name="page_size" value={state.pageSize} /> : null}
      {search ? (
        <label className="flex min-w-56 flex-1 flex-col text-xs font-medium text-slate-600">
          Search
          <input
            type="search"
            name="q"
            defaultValue={state.q}
            placeholder={search}
            maxLength={100}
            className={`mt-1 ${control}`}
          />
        </label>
      ) : null}
      {text.map((t) => (
        <label key={t.name} className="flex flex-col text-xs font-medium text-slate-600">
          {t.label}
          <input
            name={t.name}
            defaultValue={state.filters[t.name] ?? ""}
            placeholder={t.placeholder}
            className={`mt-1 ${control}`}
          />
        </label>
      ))}
      {filters.map((f) => (
        <label key={f.name} className="flex flex-col text-xs font-medium text-slate-600">
          {f.label}
          <select name={f.name} defaultValue={state.filters[f.name] ?? ""} className={`mt-1 ${control}`}>
            <option value="">All</option>
            {f.options.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </select>
        </label>
      ))}
      {dates.map((d) => (
        <label key={d.name} className="flex flex-col text-xs font-medium text-slate-600">
          {d.label}
          <input
            type="date"
            name={d.name}
            defaultValue={state.filters[d.name] ?? ""}
            className={`mt-1 ${control}`}
          />
        </label>
      ))}
      <button
        type="submit"
        className="rounded-md bg-brand-700 px-4 py-1.5 text-sm font-medium text-white hover:bg-brand-900"
      >
        Apply
      </button>
      {active ? (
        <Link
          href={`${base}?sort=${encodeURIComponent(state.sort)}`}
          className="py-1.5 text-sm text-slate-600 underline"
        >
          Clear
        </Link>
      ) : null}
    </form>
  );
}

/** Options from codes, labelled in words. */
export function options(codes: readonly string[], label: (c: string) => string): FilterSelect["options"] {
  return codes.map((c) => ({ value: c, label: label(c) }));
}
