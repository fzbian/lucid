#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FRONTEND_DIR="${ROOT_DIR}/frontend"
BACKEND_DIR="${ROOT_DIR}/backend"

export NODE_ENV="${NODE_ENV:-production}"
export GIN_MODE="${GIN_MODE:-release}"
export HOST="${HOST:-0.0.0.0}"
export PORT="${PORT:-8082}"
export API_PORT="${API_PORT:-8080}"
export DB_SKIP_MIGRATIONS="${DB_SKIP_MIGRATIONS:-1}"

# Allow legacy MYSQL_URI env name used in some deployments.
if [[ -z "${DB_URI:-}" && -n "${MYSQL_URI:-}" ]]; then
  export DB_URI="${MYSQL_URI}"
fi

# Prevent accidental port collision between frontend and backend.
if [[ "${PORT}" == "${API_PORT}" ]]; then
  echo "[coolify] WARNING: PORT and API_PORT are equal (${PORT}). Adjusting API_PORT to 8080."
  export API_PORT=8080
fi

# If API_BASE is not provided, point the frontend proxy to the backend in this same container.
export API_BASE="${API_BASE:-http://127.0.0.1:${API_PORT}}"

# Auto mode: if build already exists, skip re-building frontend.
if [[ -z "${SKIP_FRONTEND_BUILD:-}" ]]; then
  if [[ -f "${FRONTEND_DIR}/build/index.html" ]]; then
    export SKIP_FRONTEND_BUILD=1
  else
    export SKIP_FRONTEND_BUILD=0
  fi
fi

cleanup() {
  local code=$?
  for pid in "${BACKEND_PID:-}" "${FRONTEND_PID:-}"; do
    if [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
      kill "${pid}" 2>/dev/null || true
    fi
  done
  wait "${BACKEND_PID:-}" "${FRONTEND_PID:-}" 2>/dev/null || true
  exit "${code}"
}
trap cleanup EXIT INT TERM

echo "[coolify] Root: ${ROOT_DIR}"
echo "[coolify] Frontend public port: ${PORT}"
echo "[coolify] Backend internal port: ${API_PORT}"
echo "[coolify] API_BASE: ${API_BASE}"
echo "[coolify] DB_SKIP_MIGRATIONS: ${DB_SKIP_MIGRATIONS}"
echo "[coolify] SKIP_FRONTEND_BUILD: ${SKIP_FRONTEND_BUILD}"

if [[ -z "${DB_URI:-}" ]]; then
  echo "[coolify] ERROR: Missing DB_URI (or MYSQL_URI)."
  echo "[coolify] Set DB_URI in Coolify environment variables."
  exit 1
fi

cd "${FRONTEND_DIR}"
if [[ ! -d node_modules || ! -x node_modules/.bin/react-scripts ]]; then
  echo "[coolify] Installing frontend dependencies..."
  npm ci
else
  echo "[coolify] Frontend dependencies already present."
fi

if [[ "${SKIP_FRONTEND_BUILD:-0}" != "1" ]]; then
  echo "[coolify] Building frontend..."
  npm run build
else
  echo "[coolify] SKIP_FRONTEND_BUILD=1, using existing build/"
fi

echo "[coolify] Starting backend..."
(
  cd "${BACKEND_DIR}"
  if [[ -x "./atm" ]]; then
    exec ./atm
  fi

  if command -v go >/dev/null 2>&1; then
    exec go run main.go
  fi

  echo "[coolify] ERROR: backend binary not found and go is unavailable"
  exit 1
) &
BACKEND_PID=$!

echo "[coolify] Starting frontend server..."
(
  cd "${FRONTEND_DIR}"
  exec node server/server.js
) &
FRONTEND_PID=$!

wait_for_any_exit() {
  # Bash 4.3+ supports `wait -n`; macOS bash 3.x does not.
  if wait -n "${BACKEND_PID}" "${FRONTEND_PID}" 2>/dev/null; then
    return 0
  fi

  while true; do
    if ! kill -0 "${BACKEND_PID}" 2>/dev/null; then
      wait "${BACKEND_PID}" 2>/dev/null || true
      return 0
    fi
    if ! kill -0 "${FRONTEND_PID}" 2>/dev/null; then
      wait "${FRONTEND_PID}" 2>/dev/null || true
      return 0
    fi
    sleep 1
  done
}

wait_for_any_exit
