import type { ReactNode } from "react";

export interface BarItem {
  key: string;
  label: string;
  sublabel?: string | null;
  value: number;
  /** The value as printed at the bar's tip. */
  display: string;
  /** Extra lines for the hover/focus card. */
  details: ReactNode[];
}

/**
 * Ranked horizontal bars, one series (slot 1): 16px bars from one baseline,
 * square at the baseline and 4px rounded at the end, the value at the tip.
 * Each row is focusable and shows its details on hover and focus.
 */
export function BarList({ items, caption }: { items: BarItem[]; caption: string }) {
  const max = Math.max(1, ...items.map((i) => i.value));
  return (
    <ol className="space-y-3" aria-label={caption}>
      {items.map((item) => (
        <li key={item.key} className="group relative">
          <div
            tabIndex={0}
            className="rounded-md outline-none focus-visible:ring-2 focus-visible:ring-brand-600"
            aria-label={`${item.label}: ${item.display}. ${item.details.filter((d) => typeof d === "string").join(". ")}`}
          >
            <div className="mb-1 flex items-baseline justify-between gap-3 text-sm">
              <span className="min-w-0 truncate text-[color:var(--viz-ink)]">
                {item.label}
                {item.sublabel ? (
                  <span className="text-xs text-[color:var(--viz-ink-muted)]"> · {item.sublabel}</span>
                ) : null}
              </span>
            </div>
            <div className="flex items-center gap-2">
              <div className="h-4 min-w-0 flex-1">
                <div
                  className="h-4 rounded-r transition-opacity group-hover:opacity-80"
                  style={{
                    width: `${Math.max(1, (item.value / max) * 100)}%`,
                    background: "var(--viz-series-1)",
                  }}
                />
              </div>
              <span className="w-14 shrink-0 text-right text-xs text-[color:var(--viz-ink-secondary)] tabular-nums">
                {item.display}
              </span>
            </div>
          </div>
          <div
            role="tooltip"
            className="pointer-events-none absolute top-0 right-16 z-10 hidden rounded-md border border-slate-200 bg-white px-3 py-2 text-xs shadow-md group-focus-within:block group-hover:block"
          >
            <p className="font-medium text-[color:var(--viz-ink)]">{item.label}</p>
            {item.details.map((d, i) => (
              <p key={i} className="text-[color:var(--viz-ink-secondary)]">
                {d}
              </p>
            ))}
          </div>
        </li>
      ))}
    </ol>
  );
}

export interface Part {
  key: string;
  label: string;
  value: number;
  slot: 1 | 2 | 3 | 4;
}

/**
 * One whole split into parts (at most four): a 28px tall bar of blocks with
 * 2px gaps and 4px corners, each block's share printed inside when it fits;
 * the legend names the parts in block order with their counts.
 */
export function SegmentedBar({ parts, caption }: { parts: Part[]; caption: string }) {
  const total = parts.reduce((s, p) => s + p.value, 0);
  if (total === 0) return <p className="text-sm text-slate-500">None in this period.</p>;
  const shown = parts.filter((p) => p.value > 0);
  return (
    <figure>
      <div
        className="flex h-7 w-full gap-0.5"
        role="img"
        aria-label={`${caption}: ${shown.map((p) => `${p.label} ${p.value}`).join(", ")}`}
      >
        {shown.map((p) => {
          const share = p.value / total;
          return (
            <div
              key={p.key}
              title={`${p.label}: ${p.value} (${Math.round(share * 100)}%)`}
              className="flex h-7 items-center overflow-visible rounded px-2 text-xs font-medium"
              style={{
                flexGrow: p.value,
                flexBasis: 0,
                background: `var(--viz-series-${p.slot})`,
                // White inside the fill, near-black on yellow (slot 4).
                color: p.slot === 4 ? "#0b0b0b" : "#ffffff",
              }}
            >
              {share >= 0.12 ? `${Math.round(share * 100)}%` : ""}
            </div>
          );
        })}
      </div>
      <figcaption className="mt-3">
        <ul className="flex flex-wrap gap-x-4 gap-y-1 text-xs text-[color:var(--viz-ink-secondary)]">
          {parts.map((p) => (
            <li key={p.key} className="flex items-center gap-1.5">
              <span
                aria-hidden="true"
                className="inline-block h-2.5 w-2.5 rounded-sm"
                style={{ background: `var(--viz-series-${p.slot})` }}
              />
              {p.label}
              <span className="font-medium text-[color:var(--viz-ink)] tabular-nums">{p.value}</span>
            </li>
          ))}
        </ul>
      </figcaption>
    </figure>
  );
}
