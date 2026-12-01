import type { Metadata } from "next";

import { SectionPage } from "@/components/layout/section-page";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("payouts").label };

export default function Page() {
  return <SectionPage section="payouts" />;
}
