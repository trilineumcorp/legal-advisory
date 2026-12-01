/**
 * List pages keep their state (page, search, filters, sort) in the URL, so
 * every view can be linked and the server renders it. These helpers read that
 * state from untrusted search params and build links. The API validates
 * everything again; values that are not allowed here are simply dropped.
 */

export type SearchParams = Record<string, string | string[] | undefined>;

export interface ListSpec {
  /**
   * Allowed values of each filter. A filter with `"date"` accepts YYYY-MM-DD;
   * `"uuid"` a UUID; `"code"` a short code such as `payout.` or `booking`.
   */
  filters?: Record<string, readonly string[] | "date" | "uuid" | "code">;
  /** Allowed sort keys, with a leading "-" for descending. */
  sorts: readonly string[];
  defaultSort: string;
  /** Whether the list has free-text search (`q`). */
  search?: boolean;
}

export interface ListState {
  page: number;
  pageSize: number;
  q: string;
  sort: string;
  filters: Record<string, string>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const CODE = /^[a-z][a-z0-9_.]{0,99}$/;
const PAGE_SIZES = [10, 25, 50, 100];

function first(v: string | string[] | undefined): string {
  return (Array.isArray(v) ? v[0] : v)?.trim() ?? "";
}

const PATTERNS = { date: DATE, uuid: UUID, code: CODE } as const;

function allows(allowed: readonly string[] | keyof typeof PATTERNS, value: string): boolean {
  return typeof allowed === "string" ? PATTERNS[allowed].test(value) : allowed.includes(value);
}

export function readList(params: SearchParams, spec: ListSpec): ListState {
  const page = Number.parseInt(first(params.page), 10);
  const size = Number.parseInt(first(params.page_size), 10);
  const sort = first(params.sort);
  const filters: Record<string, string> = {};
  for (const [name, allowed] of Object.entries(spec.filters ?? {})) {
    const value = first(params[name]);
    if (!value) continue;
    if (allows(allowed, value)) filters[name] = value;
  }
  return {
    page: Number.isInteger(page) && page >= 1 && page <= 100000 ? page : 1,
    pageSize: PAGE_SIZES.includes(size) ? size : 25,
    q: spec.search ? first(params.q).slice(0, 100) : "",
    sort: spec.sorts.includes(sort) ? sort : spec.defaultSort,
    filters,
  };
}

/** The query string for the API. */
export function apiQuery(state: ListState): string {
  const q = new URLSearchParams({
    page: String(state.page),
    page_size: String(state.pageSize),
    sort: state.sort,
  });
  if (state.q) q.set("q", state.q);
  for (const [k, v] of Object.entries(state.filters)) q.set(k, v);
  return q.toString();
}

/** A link to the same list with some state changed. Changing anything but the page returns to page 1. */
export function listHref(base: string, state: ListState, changes: Partial<ListState>): string {
  const next: ListState = {
    ...state,
    ...changes,
    filters: { ...state.filters, ...changes.filters },
    page: changes.page ?? 1,
  };
  const q = new URLSearchParams();
  if (next.page > 1) q.set("page", String(next.page));
  if (next.pageSize !== 25) q.set("page_size", String(next.pageSize));
  if (next.q) q.set("q", next.q);
  q.set("sort", next.sort);
  for (const [k, v] of Object.entries(next.filters)) if (v) q.set(k, v);
  return `${base}?${q.toString()}`;
}

/**
 * The sort a column header links to: ascending first for `key`, then
 * descending; columns that only sort one way keep it.
 */
export function toggleSort(current: string, key: string, sorts: readonly string[]): string {
  const asc = key;
  const desc = `-${key}`;
  const hasAsc = sorts.includes(asc);
  const hasDesc = sorts.includes(desc);
  if (current === asc && hasDesc) return desc;
  if (current === desc && hasAsc) return asc;
  return hasAsc ? asc : desc;
}

/** aria-sort for a column header. */
export function ariaSort(current: string, key: string): "ascending" | "descending" | "none" {
  if (current === key) return "ascending";
  if (current === `-${key}`) return "descending";
  return "none";
}

export function pageCount(total: number, pageSize: number): number {
  return Math.max(1, Math.ceil(total / pageSize));
}
