# Build client stage
FROM node:24-alpine AS builder
RUN corepack enable && corepack prepare pnpm@10.34.10 --activate

WORKDIR /app
COPY client ./client

WORKDIR /app/client
RUN pnpm install --frozen-lockfile && pnpm run build

# Install production server dependencies
FROM node:24-alpine AS server-deps
RUN corepack enable && corepack prepare pnpm@10.34.10 --activate

WORKDIR /usr/src/app
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --prod --frozen-lockfile

# Production runtime stage
FROM node:24-alpine AS production
RUN apk upgrade --no-cache \
  && apk add --no-cache tini \
  && rm -rf \
    /usr/local/lib/node_modules \
    /usr/local/bin/npm \
    /usr/local/bin/npx \
    /usr/local/bin/corepack \
    /opt/yarn* \
    /usr/local/bin/yarn \
    /usr/local/bin/yarnpkg

WORKDIR /usr/src/app
ENV NODE_ENV=production

COPY --from=server-deps --chown=node:node /usr/src/app/node_modules ./node_modules
COPY --chown=node:node package.json server.js start.js ./
COPY --chown=node:node controllers ./controllers
COPY --chown=node:node routes ./routes
COPY --chown=node:node validators ./validators

# Step 1: Copy original public directory (contains letters, favicon, etc.)
COPY --chown=node:node public ./public

# Step 2: Copy built client assets (merging/overwriting)
# Vite outputted to ../public in the build stage, which is /app/public
COPY --from=builder --chown=node:node /app/public ./public

USER node
EXPOSE 5001
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node", "start.js"]
