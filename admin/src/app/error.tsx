"use client";

import { StatusPage } from "@/components/ui/status-page";

/** Generic error boundary. Never renders error details, only the digest for support. */
export default function ErrorBoundary({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  return (
    <StatusPage
      code="Error"
      title="Something went wrong"
      message={error.digest ? `Reference: ${error.digest}` : "Please try again."}
    >
      <button
        type="button"
        onClick={reset}
        className="rounded-md bg-brand-700 px-4 py-2 text-sm font-medium text-white hover:bg-brand-900"
      >
        Try again
      </button>
    </StatusPage>
  );
}
