"use client";

import { useState, useTransition } from "react";

import type { ActionState } from "@/components/console/confirm-action";

/**
 * A ticket attachment: asks for a short-lived link when clicked (the API logs
 * who opened which file) and then shows it. The link is never stored.
 */
export function AttachmentLink({
  filename,
  detail,
  getLink,
}: {
  filename: string;
  detail: string;
  getLink: () => Promise<ActionState>;
}) {
  const [state, setState] = useState<ActionState>({});
  const [pending, start] = useTransition();
  return (
    <span className="inline-flex flex-wrap items-center gap-2 rounded-md border border-slate-200 bg-white px-2.5 py-1.5 text-xs">
      <span aria-hidden="true">📎</span>
      <span className="font-medium text-slate-800">{filename}</span>
      <span className="text-slate-500">{detail}</span>
      {state.ok && state.message ? (
        <a
          href={state.message}
          target="_blank"
          rel="noopener noreferrer"
          className="font-medium text-brand-700 underline"
        >
          Open (expires shortly)
        </a>
      ) : (
        <button
          type="button"
          disabled={pending}
          onClick={() => start(async () => setState(await getLink()))}
          className="rounded border border-slate-300 px-1.5 py-0.5 hover:bg-slate-100 disabled:opacity-50"
        >
          {pending ? "…" : "Get link"}
        </button>
      )}
      {state.error ? <span className="text-red-700">{state.error}</span> : null}
    </span>
  );
}
