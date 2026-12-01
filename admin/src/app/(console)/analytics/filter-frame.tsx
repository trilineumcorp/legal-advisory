"use client";

import { usePathname, useRouter } from "next/navigation";
import { useTransition, type FormEvent, type ReactNode } from "react";

import type { Preset } from "@/lib/console/analytics";

const control =
  "rounded-md border border-slate-300 bg-white px-3 py-1.5 text-sm focus:border-brand-600 focus:ring-2 focus:ring-brand-100 focus:outline-none";

/**
 * The one filter row above every figure on the page: date presets first,
 * then a custom range and the bucket size. While the next report loads, the
 * current one stays on screen, dimmed (no skeleton, no layout jump).
 */
export function FilterFrame({
  presets,
  from,
  to,
  interval,
  children,
}: {
  presets: Preset[];
  from: string;
  to: string;
  interval: string;
  children: ReactNode;
}) {
  const router = useRouter();
  const pathname = usePathname();
  const [pending, start] = useTransition();

  function go(next: { from: string; to: string; interval?: string }) {
    const q = new URLSearchParams({ from: next.from, to: next.to });
    if (next.interval) q.set("interval", next.interval);
    start(() => router.push(`${pathname}?${q.toString()}`, { scroll: false }));
  }

  function submit(ev: FormEvent<HTMLFormElement>) {
    ev.preventDefault();
    const form = new FormData(ev.currentTarget);
    const get = (k: string) => {
      const v = form.get(k);
      return typeof v === "string" ? v : "";
    };
    go({ from: get("from"), to: get("to"), interval: get("interval") });
  }

  return (
    <>
      <div className="mb-6 flex flex-wrap items-end gap-x-4 gap-y-3">
        <nav aria-label="Date range" className="flex flex-wrap gap-1.5">
          {presets.map((p) => {
            const selected = p.from === from && p.to === to;
            return (
              <button
                key={p.key}
                type="button"
                aria-pressed={selected}
                onClick={() => go({ from: p.from, to: p.to })}
                className={`rounded-md border px-3 py-1.5 text-sm ${
                  selected
                    ? "border-brand-700 bg-brand-700 font-medium text-white"
                    : "border-slate-300 bg-white text-slate-700 hover:bg-slate-100"
                }`}
              >
                {p.label}
              </button>
            );
          })}
        </nav>
        <form onSubmit={submit} className="flex flex-wrap items-end gap-3" key={`${from}-${to}-${interval}`}>
          <label className="flex flex-col text-xs font-medium text-slate-600">
            From
            <input type="date" name="from" required defaultValue={from} className={`mt-1 ${control}`} />
          </label>
          <label className="flex flex-col text-xs font-medium text-slate-600">
            To
            <input type="date" name="to" required defaultValue={to} className={`mt-1 ${control}`} />
          </label>
          <label className="flex flex-col text-xs font-medium text-slate-600">
            Group by
            <select name="interval" defaultValue={interval} className={`mt-1 ${control}`}>
              <option value="day">Day</option>
              <option value="week">Week</option>
              <option value="month">Month</option>
            </select>
          </label>
          <button
            type="submit"
            className="rounded-md bg-brand-700 px-4 py-1.5 text-sm font-medium text-white hover:bg-brand-900"
          >
            Apply
          </button>
        </form>
        {pending ? (
          <span role="status" className="pb-2 text-xs text-slate-500">
            Updating…
          </span>
        ) : null}
      </div>
      <div aria-busy={pending} className={`transition-opacity ${pending ? "opacity-50" : ""}`}>
        {children}
      </div>
    </>
  );
}
