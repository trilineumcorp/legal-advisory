import type { NextConfig } from "next";

const securityHeaders = [
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "no-referrer" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=(), payment=()" },
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
  { key: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains" },
];

const nextConfig: NextConfig = {
  // Every admin page is authenticated and served with a per-request CSP nonce
  // (see src/proxy.ts), so pages must render per request. Cache Components'
  // static shells add little for an internal console, so they are disabled.
  cacheComponents: false,
  output: "standalone",
  poweredByHeader: false,
  reactStrictMode: true,
  // Dev-only. The dev-tools badge injects inline styles without the CSP nonce, so the
  // strict style-src (src/lib/security/csp.ts) leaves it unstyled and it overlaps the sidebar.
  // Has no effect on production builds.
  devIndicators: false,
  experimental: {
    agentUpgrade: "security",
    // Support replies upload up to five 10 MB files through a server action.
    serverActions: { bodySizeLimit: "52mb" },
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
  async headers() {
    return [{ source: "/:path*", headers: securityHeaders }];
  },
};

export default nextConfig;
