import type { Metadata } from "next";
import Link from "next/link";

import { StatusPage } from "@/components/ui/status-page";

export const metadata: Metadata = { title: "Access denied" };

export default function ForbiddenPage() {
  return (
    <StatusPage
      code="403"
      title="Access denied"
      message="Your role does not include permission for this section. Ask a super admin if you need access."
    >
      <Link href="/dashboard" className="text-sm font-medium text-brand-700 hover:underline">
        Back to dashboard
      </Link>
    </StatusPage>
  );
}
