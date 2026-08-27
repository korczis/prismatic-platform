#!/usr/bin/env bash
# quality-fast.sh — WRAPPER over the canonical validation graph (FAST profile)
#
# Canonical implementation: apps/prismatic_dev — `mix dev.validate fast`
# Status: WRAP_TEMPORARILY (canonicalization-matrix.json); deletion owned by
# EPIC 6 of the tooling-consolidation program once all callers migrate.
#
# This script no longer CONTAINS validation semantics. The historical semantics
# (format + compile + ZERO/SEAL grep) are absorbed by the canonical graph:
# format_check + compile_affected + doctrines_changed (the zero/seal pillars are a
# superset of the original grep step — see parity-old-baseline.md, decision D3).
#
# Legacy compatibility:
#   --changed-only        accepted and ignored (staged mode is the default)
#   SKIP_FORMAT_CHECK=1   deprecated and IGNORED — the canonical graph never
#                         skips its cheapest gate (strictly stronger, never
#                         weaker; documented in the EPIC 1 parity report)

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

if [ "${SKIP_FORMAT_CHECK:-0}" = "1" ]; then
  echo "[deprecated] SKIP_FORMAT_CHECK=1 is ignored — canonical FAST always checks format" >&2
fi

for arg in "$@"; do
  case "$arg" in
    --changed-only) ;; # historical default, no-op
    *)
      echo "[quality-fast wrapper] unknown argument: $arg (see: mix help dev.validate)" >&2
      exit 2
      ;;
  esac
done

exec mix dev.validate fast --context "${PRISMATIC_VALIDATE_CONTEXT:-developer}"
