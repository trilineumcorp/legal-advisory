# syntax=docker/dockerfile:1.7
#
# Production image for the Legal Advisory admin console (Next.js standalone
# output). Used by the Railway service legaladvisory-admin (root directory
# /admin; docs/RAILWAY_SETUP.md) and buildable anywhere:
#
#   docker build -t legaladvisory-admin admin
#
# No configuration or secret is baked in: the console reads APP_ENV,
# API_BASE_URL, ADMIN_PUBLIC_URL and API_TIMEOUT_MS at run time (src/lib/env.ts),
# and there are no NEXT_PUBLIC_ variables, so the same image serves every
# environment. The base image is pinned by digest; update it deliberately.

ARG NODE_IMAGE=node:22.23.5-alpine@sha256:1314fb30ec37592d5845e5a160d522c0e680972aa534549940b8d73bde88481a

FROM ${NODE_IMAGE} AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --no-audit --no-fund

FROM ${NODE_IMAGE} AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM ${NODE_IMAGE}
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    APP_ENV=production \
    HOSTNAME=0.0.0.0
# The runtime needs only `node`. The base image's package managers (npm,
# npx, corepack, yarn) are removed: they are unused at run time and bring
# their own vulnerable dependencies into the image scan.
RUN rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx \
      /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-*
# The standalone server and its traced dependencies only; static assets are
# served by the same server. Owned by root, run as the unprivileged "node" user.
COPY --from=build /app/.next/standalone ./
COPY --from=build /app/.next/static ./.next/static
USER node
# Documentation only: the server listens on PORT, which Railway sets
# (Next's standalone server reads PORT and HOSTNAME); 3000 when unset.
EXPOSE 3000
HEALTHCHECK --interval=15s --timeout=5s --start-period=20s --retries=3 \
    CMD ["node", "-e", "fetch('http://127.0.0.1:'+(process.env.PORT||3000)+'/api/health').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"]
CMD ["node", "server.js"]
