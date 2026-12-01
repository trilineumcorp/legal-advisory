import Link from "next/link";

import { StatusPage } from "@/components/ui/status-page";

export default function NotFound() {
  return (
    <StatusPage code="404" title="Page not found" message="The page you requested does not exist.">
      <Link href="/dashboard" className="text-sm font-medium text-brand-700 hover:underline">
        Back to dashboard
      </Link>
    </StatusPage>
  );
}
