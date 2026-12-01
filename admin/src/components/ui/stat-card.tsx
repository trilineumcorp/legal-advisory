/** KPI tile. Shows an em dash until a value is supplied by the metrics API. */
export function StatCard({ label, value }: { label: string; value?: string }) {
  return (
    <div className="rounded-xl border border-slate-200 bg-white p-5">
      <p className="text-sm text-slate-500">{label}</p>
      <p className="mt-2 text-2xl font-semibold tabular-nums">{value ?? "—"}</p>
    </div>
  );
}
