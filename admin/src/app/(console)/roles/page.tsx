import type { Metadata } from "next";

import { SectionPage } from "@/components/layout/section-page";
import { navItem } from "@/lib/navigation";

export const metadata: Metadata = { title: navItem("roles").label };

export default function Page() {
  return <SectionPage section="roles" />;
}
