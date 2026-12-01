import type { Metadata } from "next";
import { headers } from "next/headers";

import "./globals.css";

export const metadata: Metadata = {
  title: { default: "Legal Advisory Admin", template: "%s · Legal Advisory Admin" },
  description: "Internal administration console for the Legal Advisory platform.",
  robots: { index: false, follow: false },
};

export default async function RootLayout({ children }: LayoutProps<"/">) {
  // Reading request headers renders every page per request, which is required
  // for the CSP nonce set in src/proxy.ts to be applied to Next.js scripts.
  await headers();
  return (
    <html lang="en">
      <body className="min-h-screen">{children}</body>
    </html>
  );
}
