import Link from "next/link";

import type { Failure } from "@/lib/api/admin";

/** A page's data could not be loaded: what the API said, and a way to try again. */
export function ErrorState({ failure, retryHref }: { failure: Failure; retryHref: string }) {
  return (
    <div role="alert" className="rounded-xl border border-red-200 bg-red-50 px-6 py-10 text-center">
      <p className="text-sm font-medium text-red-900">This could not be loaded.</p>
      <p className="mt-1 text-sm text-red-800">{failure.message}</p>
      <Link
        href={retryHref}
        className="mt-4 inline-block rounded-md bg-red-700 px-4 py-2 text-sm font-medium text-white hover:bg-red-800"
      >
        Try again
      </Link>
    </div>
  );
}
