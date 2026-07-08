#!/usr/bin/env bash
# Stop lab agents (keep output/ for inspection). Full cleanup: vault-nomad-lab-clean.sh
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)/output"
for pidf in "$OUTPUT_DIR/nomad-vault-lab.pid" "$OUTPUT_DIR/vault-lab.pid"; do
  [[ -f "$pidf" ]] && kill "$(cat "$pidf")" 2>/dev/null && echo "stopped: $(basename "$pidf")" || echo "not running: $(basename "$pidf")"
done
