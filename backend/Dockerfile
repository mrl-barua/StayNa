# Multi-stage build for the StayNa NestJS API.
# Stage 1 compiles TypeScript; stage 2 is the slim runtime image.

# ---- builder ----
FROM node:20-bookworm-slim AS builder
WORKDIR /app
# Prisma's query engine needs OpenSSL present at generate time.
RUN apt-get update && apt-get install -y --no-install-recommends openssl \
    && rm -rf /var/lib/apt/lists/*
COPY package*.json ./
RUN npm ci
COPY prisma ./prisma
RUN DATABASE_URL="postgresql://dummy:dummy@localhost/dummy" npx prisma generate
COPY . .
RUN npm run build

# ---- runner ----
FROM node:20-bookworm-slim AS runner
WORKDIR /app
ENV NODE_ENV=production
RUN apt-get update && apt-get install -y --no-install-recommends openssl \
    && rm -rf /var/lib/apt/lists/*
# node_modules is copied whole (incl. the Prisma CLI) so `migrate deploy`
# can run at container start.
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma
COPY package*.json ./
EXPOSE 3001
# Apply any pending migrations, then start the API. migrate deploy is
# idempotent and never resets data, so it is safe on every boot.
CMD ["sh", "-c", "npx prisma migrate deploy && node dist/main"]
