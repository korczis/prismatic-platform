#!/bin/bash
#
# run-mcp-service.sh — wrapper script for launchd / brew services
#
# Starts prismatic_web Phoenix server which hosts the MCP HTTP API at
# /api/mcp/*. Designed to be invoked by ~/Library/LaunchAgents/com.prismatic.mcp.plist.
#
# Why a wrapper:
#   launchd inherits a minimal PATH (/usr/bin:/bin:/usr/sbin:/sbin) and does
#   NOT see asdf shims (~/.asdf/shims) or Homebrew binaries (/opt/homebrew/bin).
#   This wrapper sets up PATH so Erlang/Elixir/mix resolve correctly to the
#   versions pinned in .tool-versions (erlang 28.1, elixir 1.19.0-otp-28).
#
# What it starts:
#   `mix phx.server` from the platform root, which starts the full umbrella
#   in default product mode (where prismatic_mcp is included). The MCP HTTP
#   API becomes available at http://localhost:4000/api/mcp/*.
#
# Logs:
#   Stdout/stderr are routed by launchd to ~/Library/Logs/prismatic-mcp.{out,err}.log
#   per the plist's StandardOutPath / StandardErrorPath keys.
#
# Restart on crash:
#   launchd's KeepAlive (Crashed=true) restarts the service if it exits
#   non-zero. ThrottleInterval=10 prevents tight crash loops.

set -euo pipefail

# --- PATH setup ---------------------------------------------------------------
# asdf v0.16+ (Homebrew install) places shims at ~/.asdf/shims. Prepend so
# Erlang/Elixir resolve to the project's pinned versions per .tool-versions.
export PATH="$HOME/.asdf/shims:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
export ASDF_DATA_DIR="${ASDF_DATA_DIR:-$HOME/.asdf}"

# --- Working directory --------------------------------------------------------
cd /Users/korczis/dev/prismatic-platform

# --- Phoenix / Mix env --------------------------------------------------------
# MIX_ENV=dev for local dev (default for the platform). For production-like
# behaviour, override via plist EnvironmentVariables.
export MIX_ENV="${MIX_ENV:-dev}"

# Phoenix server flag — required for `mix phx.server` to keep the BEAM running
# (otherwise it returns immediately).
export PHX_SERVER="true"

# --- Pre-flight ---------------------------------------------------------------
# Sanity-check that mix resolves before exec. Helps diagnose PATH issues from
# the launchd error log without having to read BEAM startup output.
if ! command -v mix >/dev/null 2>&1; then
  echo "[run-mcp-service] FATAL: 'mix' not on PATH after asdf shim setup" >&2
  echo "[run-mcp-service] PATH=$PATH" >&2
  echo "[run-mcp-service] Check that asdf is installed and .tool-versions is present" >&2
  exit 127
fi

if [[ ! -f mix.exs ]]; then
  echo "[run-mcp-service] FATAL: mix.exs not found in $(pwd)" >&2
  exit 1
fi

# --- Optional .env sourcing ---------------------------------------------------
# If MIX_ENV=prod, runtime.exs requires SECRET_KEY_BASE + LIVE_VIEW_SIGNING_SALT.
# Source .env (gitignored) so user can keep secrets out of the plist.
if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
  echo "[run-mcp-service] sourced .env"
fi

# --- Boot ---------------------------------------------------------------------
# `exec` replaces this shell with mix, so launchd tracks the BEAM PID directly
# (no orphaned wrapper process).
echo "[run-mcp-service] Starting mix phx.server (MIX_ENV=$MIX_ENV PHX_SERVER=true)"
exec mix phx.server
