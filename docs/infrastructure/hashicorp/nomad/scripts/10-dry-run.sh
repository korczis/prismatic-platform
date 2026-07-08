#!/usr/bin/env bash
# Dry-run validation: HCL syntax + placement plan. Requires nomad CLI
# (exits 2 with a clear message if missing — see 01-install-notes.md).
# `nomad job validate` is offline; `job plan` needs the lab agent running.
source "$(dirname "$0")/lib.sh"
lab_guard_env
JOBS_DIR="$(cd "$(dirname "$0")/../jobs" && pwd)"

for j in "$JOBS_DIR"/*.nomad.hcl; do
  echo "== validate: $j"
  nomad job validate "$j"
done

if nomad agent-info >/dev/null 2>&1; then
  lab_guard_agent
  for j in "$JOBS_DIR"/*.nomad.hcl; do
    echo "== plan: $j"
    nomad job plan "$j" || true   # plan exit 1 = allocations would change; informational here
  done
else
  echo "NOTE: lab agent not running — validate done, plan skipped (start with 20-lab-up.sh)"
fi
