"use client";

import { useEffect, useId, useMemo, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";

import {
  bucketLabel,
  formatValue,
  niceTicks,
  type Interval,
  type ValueFormat,
} from "@/lib/console/chart-format";

export interface ChartSeries {
  key: string;
  label: string;
  /** Categorical slot (fixed order, see globals.css). */
  slot: 1 | 2 | 3 | 4;
}

export interface ChartPoint {
  bucket: string;
  values: Record<string, number | null>;
}

const color = (slot: number) => `var(--viz-series-${slot})`;

const MARGIN = { top: 16, right: 72, bottom: 28 };
const AXIS_FONT = 11;

function useWidth(fallback: number) {
  const ref = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(fallback);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const ro = new ResizeObserver(([entry]) => {
      if (entry) setWidth(Math.max(280, Math.floor(entry.contentRect.width)));
    });
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  return [ref, width] as const;
}

/**
 * A time-series line chart on one axis: 2px lines, an end dot and end value
 * per series (dropped when they would collide), a crosshair with one tooltip
 * listing every series, keyboard stepping (arrow keys), a legend for two or
 * more series, and a table view with every value.
 */
export function LineChart({
  title,
  series,
  points,
  interval,
  format,
  height = 240,
}: {
  title: string;
  series: ChartSeries[];
  points: ChartPoint[];
  interval: Interval;
  format: ValueFormat;
  height?: number;
}) {
  const [ref, width] = useWidth(640);
  const [active, setActive] = useState<number | null>(null);
  const tableId = useId();

  const max = useMemo(
    () => Math.max(0, ...points.flatMap((p) => series.map((s) => p.values[s.key] ?? 0))),
    [points, series],
  );
  const ticks = niceTicks(format === "percent" ? Math.min(Math.max(max, 0.05), 1) : max);
  const top = ticks[ticks.length - 1] ?? 1;
  const tickLabels = ticks.map((t) => formatValue(t, format, true));
  const left = Math.max(...tickLabels.map((l) => l.length)) * 7 + 12;
  const plotW = Math.max(40, width - left - MARGIN.right);
  const plotH = height - MARGIN.top - MARGIN.bottom;
  const n = points.length;
  const x = (i: number) => left + (n <= 1 ? plotW / 2 : (i * plotW) / (n - 1));
  const y = (v: number) => MARGIN.top + plotH - (v / top) * plotH;

  // Fewer x labels when they would overlap (about 64px each).
  const stride = Math.max(1, Math.ceil(n / Math.max(1, Math.floor(plotW / 64))));

  const paths = series.map((s) => {
    let d = "";
    let pen = false;
    points.forEach((p, i) => {
      const v = p.values[s.key];
      if (v === null || v === undefined) {
        pen = false;
        return;
      }
      d += `${pen ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`;
      pen = true;
    });
    return d;
  });

  // End labels: the last value of each series, skipped where two would collide.
  const ends = series
    .map((s) => {
      for (let i = n - 1; i >= 0; i--) {
        const v = points[i]?.values[s.key];
        if (v !== null && v !== undefined) return { s, i, v, cy: y(v) };
      }
      return null;
    })
    .filter((e): e is NonNullable<typeof e> => e !== null);
  const labelled = new Set<string>();
  const placed: number[] = [];
  for (const e of [...ends].sort((a, b) => a.cy - b.cy)) {
    if (placed.every((p) => Math.abs(p - e.cy) >= 14)) {
      placed.push(e.cy);
      labelled.add(e.s.key);
    }
  }

  function pick(ev: PointerEvent<SVGRectElement>) {
    const rect = ev.currentTarget.getBoundingClientRect();
    const px = ev.clientX - rect.left;
    const i = n <= 1 ? 0 : Math.round((px / rect.width) * (n - 1));
    setActive(Math.min(n - 1, Math.max(0, i)));
  }

  function onKey(ev: KeyboardEvent<HTMLDivElement>) {
    if (n === 0) return;
    if (ev.key === "ArrowRight" || ev.key === "ArrowLeft") {
      ev.preventDefault();
      const step = ev.key === "ArrowRight" ? 1 : -1;
      setActive((a) => Math.min(n - 1, Math.max(0, (a ?? (step > 0 ? -1 : n)) + step)));
    } else if (ev.key === "Escape") {
      setActive(null);
    }
  }

  const activePoint = active === null ? null : points[active];
  const tipLeft = active === null ? 0 : x(active);
  const tipOnLeft = tipLeft > width * 0.6;

  return (
    <div>
      {series.length > 1 ? (
        <ul className="mb-3 flex flex-wrap gap-x-4 gap-y-1 text-xs text-[color:var(--viz-ink-secondary)]">
          {series.map((s) => (
            <li key={s.key} className="flex items-center gap-1.5">
              <span
                aria-hidden="true"
                className="inline-block h-0.5 w-4 rounded"
                style={{ background: color(s.slot) }}
              />
              {s.label}
            </li>
          ))}
        </ul>
      ) : null}
      <div
        ref={ref}
        className="relative rounded-md outline-none focus-visible:ring-2 focus-visible:ring-brand-600"
        tabIndex={0}
        role="group"
        aria-label={`${title}. Use the left and right arrow keys to read each ${interval}; every value is also in the table below.`}
        aria-describedby={tableId}
        onKeyDown={onKey}
        onBlur={() => setActive(null)}
      >
        <svg width={width} height={height} className="block max-w-full" aria-hidden="true">
          {ticks.map((t, i) => (
            <g key={t}>
              <line
                x1={left}
                x2={left + plotW}
                y1={y(t)}
                y2={y(t)}
                stroke={i === 0 ? "var(--viz-axis)" : "var(--viz-grid)"}
                strokeWidth={1}
                shapeRendering="crispEdges"
              />
              <text
                x={left - 8}
                y={y(t)}
                dy="0.32em"
                textAnchor="end"
                fontSize={AXIS_FONT}
                fill="var(--viz-ink-muted)"
                style={{ fontVariantNumeric: "tabular-nums" }}
              >
                {tickLabels[i]}
              </text>
            </g>
          ))}
          {points.map((p, i) =>
            i % stride === 0 ? (
              <text
                key={p.bucket}
                x={x(i)}
                y={height - 8}
                textAnchor="middle"
                fontSize={AXIS_FONT}
                fill="var(--viz-ink-muted)"
              >
                {bucketLabel(p.bucket, interval)}
              </text>
            ) : null,
          )}
          {active !== null ? (
            <line
              x1={x(active)}
              x2={x(active)}
              y1={MARGIN.top}
              y2={MARGIN.top + plotH}
              stroke="var(--viz-axis)"
              strokeWidth={1}
              shapeRendering="crispEdges"
            />
          ) : null}
          {series.map((s, si) => (
            <path
              key={s.key}
              d={paths[si]}
              fill="none"
              stroke={color(s.slot)}
              strokeWidth={2}
              strokeLinejoin="round"
              strokeLinecap="round"
            />
          ))}
          {ends.map((e) => (
            <g key={e.s.key}>
              <circle
                cx={x(e.i)}
                cy={e.cy}
                r={4}
                fill={color(e.s.slot)}
                stroke="var(--viz-surface)"
                strokeWidth={2}
              />
              {labelled.has(e.s.key) ? (
                <text x={x(e.i) + 9} y={e.cy} dy="0.32em" fontSize={12} fill="var(--viz-ink-secondary)">
                  {formatValue(e.v, format, true)}
                </text>
              ) : null}
            </g>
          ))}
          {activePoint
            ? series.map((s) => {
                const v = activePoint.values[s.key];
                return v === null || v === undefined ? null : (
                  <circle
                    key={s.key}
                    cx={x(active ?? 0)}
                    cy={y(v)}
                    r={4}
                    fill={color(s.slot)}
                    stroke="var(--viz-surface)"
                    strokeWidth={2}
                  />
                );
              })
            : null}
          <rect
            x={left}
            y={MARGIN.top}
            width={plotW}
            height={plotH}
            fill="transparent"
            onPointerMove={pick}
            onPointerDown={pick}
            onPointerLeave={() => setActive(null)}
          />
        </svg>
        {activePoint ? (
          <div
            role="status"
            className="pointer-events-none absolute top-2 z-10 min-w-36 rounded-md border border-slate-200 bg-white px-3 py-2 text-xs shadow-md"
            style={tipOnLeft ? { right: width - tipLeft + 12 } : { left: tipLeft + 12 }}
          >
            <p className="mb-1 text-[color:var(--viz-ink-muted)]">
              {interval === "week" ? "Week of " : ""}
              {bucketLabel(activePoint.bucket, interval)}
            </p>
            <ul className="space-y-0.5">
              {series.map((s) => (
                <li key={s.key} className="flex items-center gap-2">
                  <span
                    aria-hidden="true"
                    className="inline-block h-0.5 w-3 rounded"
                    style={{ background: color(s.slot) }}
                  />
                  <span className="font-semibold text-[color:var(--viz-ink)] tabular-nums">
                    {formatValue(activePoint.values[s.key] ?? null, format)}
                  </span>
                  <span className="text-[color:var(--viz-ink-secondary)]">{s.label}</span>
                </li>
              ))}
            </ul>
          </div>
        ) : null}
      </div>
      <details className="mt-2 text-xs">
        <summary className="cursor-pointer text-[color:var(--viz-ink-secondary)] hover:text-[color:var(--viz-ink)]">
          Show as table
        </summary>
        <div className="mt-2 max-h-64 overflow-auto">
          <table id={tableId} className="w-full text-left">
            <caption className="sr-only">{title}</caption>
            <thead>
              <tr className="text-[color:var(--viz-ink-muted)]">
                <th scope="col" className="py-1 pr-3 font-medium">
                  {interval === "month" ? "Month" : interval === "week" ? "Week of" : "Day"}
                </th>
                {series.map((s) => (
                  <th key={s.key} scope="col" className="py-1 pr-3 text-right font-medium">
                    {s.label}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 tabular-nums">
              {points.map((p) => (
                <tr key={p.bucket}>
                  <th scope="row" className="py-1 pr-3 font-normal">
                    {bucketLabel(p.bucket, interval)}
                  </th>
                  {series.map((s) => (
                    <td key={s.key} className="py-1 pr-3 text-right">
                      {formatValue(p.values[s.key] ?? null, format)}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </div>
  );
}
