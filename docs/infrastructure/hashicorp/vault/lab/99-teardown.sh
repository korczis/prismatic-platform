#!/usr/bin/env bash
# Tear the LAB down: kill the dev server (in-memory, nothing persists),
# shred rendered files. Safe to run repeatedly.
set -uo pipefail
LAB_RUNTIME_DIR="${LAB_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-/tmp}/vault-lab}"
# Anchored match: only the vault binary itself, never a wrapper shell whose
# command line merely contains the same string (self-kill hazard, found 2026-07-07).
pkill -f '^vault server -dev' && echo "dev server stopped" || echo "no dev server running"
if [[ -d "$LAB_RUNTIME_DIR" ]]; then
  find "$LAB_RUNTIME_DIR" -type f -exec shred -u {} \; 2>/dev/null || true
  rm -rf "$LAB_RUNTIME_DIR"   # rmdir would leave now-empty subdirs behind
  echo "runtime dir cleaned: $LAB_RUNTIME_DIR"
fi
