#!/usr/bin/env bash
# Tear the LAB down. Anchored pkill only (self-kill hazard — vault lab F4).
set -uo pipefail
LAB_DATA_DIR="$HOME/.nomad-lab"
if [[ -f "$LAB_DATA_DIR/agent.pid" ]]; then
  kill "$(cat "$LAB_DATA_DIR/agent.pid")" 2>/dev/null && echo "lab agent stopped (pid file)" || true
fi
pkill -f "^nomad agent -config=$LAB_DATA_DIR" 2>/dev/null && echo "lab agent stopped (pattern)" || echo "no lab agent running"
sleep 1
rm -rf "$LAB_DATA_DIR"
echo "lab data dir removed: $LAB_DATA_DIR"
