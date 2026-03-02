FROM node:20-alpine AS frontend-builder
WORKDIR /app/frontend

COPY frontend/package*.json ./
RUN npm ci

COPY frontend/ ./
RUN npm run build
RUN npm prune --omit=dev && npm cache clean --force

FROM golang:1.23-alpine AS backend-builder
WORKDIR /app/backend

COPY backend/go.mod backend/go.sum ./
RUN go mod download

COPY backend/ ./
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/atm ./main.go

FROM node:20-alpine AS runtime
WORKDIR /app

RUN apk add --no-cache bash ca-certificates tzdata && addgroup -S app && adduser -S -G app app

# Frontend runtime artifacts
COPY --from=frontend-builder /app/frontend/build ./frontend/build
COPY --from=frontend-builder /app/frontend/server ./frontend/server
COPY --from=frontend-builder /app/frontend/package*.json ./frontend/
COPY --from=frontend-builder /app/frontend/node_modules ./frontend/node_modules

# Backend binary
COPY --from=backend-builder /out/atm ./backend/atm

# Entrypoint
COPY start-coolify.sh ./start-coolify.sh

RUN chmod +x ./start-coolify.sh \
  && mkdir -p /app/backend/uploads /data \
  && chown -R app:app /app /data

ENV NODE_ENV=production
ENV GIN_MODE=release
ENV HOST=0.0.0.0
ENV PORT=8082
ENV API_PORT=8080
ENV API_BASE=http://127.0.0.1:8080
ENV DB_SKIP_MIGRATIONS=1
ENV SKIP_FRONTEND_BUILD=1
ENV DB_PATH=/data/db.sqlite

EXPOSE 8082 8080

USER app

CMD ["./start-coolify.sh"]
