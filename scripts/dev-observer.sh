#!/usr/bin/env bash
set -euo pipefail

# Brutálně jednoduchý Prismatic Phoenix runtime observer
# Žádný framework, jen šroubovák.

# Port: explicitní PORT > WOS worktree PHX_PORT > 4000.
# NIKDY 4100 jako default — koliduje s always-on service substrate (#1823).
PORT="${PORT:-${PHX_PORT:-4000}}"
MIX_ENV="${MIX_ENV:-dev}"
SESSION="$(date +%Y%m%d-%H%M%S)"
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
LOG_DIR="${ROOT}/.claude/runtime/logs"
PID_DIR="${ROOT}/.claude/runtime/pids"
REPORTS_DIR="${ROOT}/.claude/runtime/reports"
LOG_FILE="${LOG_DIR}/phx-server-${SESSION}.log"
PID_FILE="${PID_DIR}/phx-server-${PORT}.pid"

# Vytvoř adresáře
mkdir -p "${LOG_DIR}" "${PID_DIR}" "${REPORTS_DIR}"

cd "${ROOT}"

# Uložit current log pointer
echo "${LOG_FILE}" > "${ROOT}/.claude/runtime/current-log"

# Kontrola portu — auto-bump na volný místo tvrdého exitu
while lsof -tiTCP:"${PORT}" -sTCP:LISTEN >/dev/null 2>&1; do
  echo "⚠️  Port ${PORT} obsazený, zkouším $((PORT+1))"
  PORT=$((PORT+1))
done
PID_FILE="${PID_DIR}/phx-server-${PORT}.pid"

echo "🚀 Starting Prismatic Phoenix server"
echo "Port: ${PORT}"
echo "MIX_ENV: ${MIX_ENV}"
echo "Session: ${SESSION}"
echo "Log: ${LOG_FILE}"
echo ""

# Environment setup
export PORT="${PORT}"
export MIX_ENV="${MIX_ENV}"
export PHX_SERVER=true
export PRISMATIC_OBSERVER_SESSION="${SESSION}"
export PRISMATIC_RUNTIME_LOG="${LOG_FILE}"

echo "📝 Environment variables:"
echo "  PORT=${PORT}"
echo "  MIX_ENV=${MIX_ENV}"
echo "  PHX_SERVER=${PHX_SERVER}"
echo "  PRISMATIC_OBSERVER_SESSION=${SESSION}"
echo ""

# Cleanup funkce
cleanup() {
  echo ""
  echo "🛑 Stopping dev observer session ${SESSION}"
  if [[ -n "${PHX_PID:-}" ]] && kill -0 "${PHX_PID}" 2>/dev/null; then
    kill "${PHX_PID}" 2>/dev/null || true
  fi
  rm -f "${PID_FILE}"
  echo "✅ Cleanup complete"
}

trap cleanup EXIT

echo "🔥 Starting Phoenix server with log tee..."
echo "📊 Use 'tail -f ${LOG_FILE}' in another terminal to monitor"
echo "🔍 Or run: rg 'ERROR|CRASH|WARN' ${LOG_FILE}"
echo ""

# Spustit Phoenix server s tee do logu.
# Process substitution drží `mix` jako přímý job → $! je skutečný PID
# serveru (ne PID tee/subshellu), takže PID_FILE je použitelný pro signály.
PORT="${PORT}" MIX_ENV="${MIX_ENV}" PHX_SERVER=true \
  mix phx.server > >(tee -a "${LOG_FILE}") 2>&1 &
PHX_PID=$!
echo "${PHX_PID}" > "${PID_FILE}"
wait "${PHX_PID}"
