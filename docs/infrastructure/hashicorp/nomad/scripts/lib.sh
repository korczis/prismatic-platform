#!/usr/bin/env bash
# Nomad LAB common env + guards. Refuses to talk to anything that is not
# the local lab agent. (Rule 11 of Prompt 4/10: every script guards against
# remote/prod endpoints.)
set -euo pipefail

LAB_DATA_DIR="$HOME/.nomad-lab"
export NOMAD_ADDR="http://127.0.0.1:4646"

lab_guard_env() {
  [[ "$NOMAD_ADDR" == "http://127.0.0.1:4646" ]] || { echo "GUARD FAIL: NOMAD_ADDR=$NOMAD_ADDR is not the lab address"; exit 1; }
  [[ -z "${NOMAD_TOKEN:-}" ]] || { echo "GUARD FAIL: NOMAD_TOKEN is set — refusing (lab has no ACL, a token implies a real cluster)"; exit 1; }
  [[ -z "${NOMAD_NAMESPACE:-}" ]] || { echo "GUARD FAIL: NOMAD_NAMESPACE is set — refusing"; exit 1; }
  command -v nomad >/dev/null || { echo "BLOCKED: nomad CLI not installed (see ../01-install-notes.md — requires explicit GO)"; exit 2; }
}

lab_guard_agent() {
  # The agent answering on 4646 must be OUR lab agent: node name + DC "lab".
  # (agent-info -json has no top-level name field — learned in the first run.)
  local nodes
  nodes=$(nomad node status 2>/dev/null) \
    || { echo "GUARD FAIL: no nomad agent reachable at $NOMAD_ADDR"; exit 1; }
  grep -E '\blab\b.*\bnomad-lab-node01\b' <<<"$nodes" >/dev/null \
    || { echo "GUARD FAIL: agent at $NOMAD_ADDR is not the lab agent (expected node nomad-lab-node01 in DC lab) — REFUSING"; exit 1; }
}

lab_wait_agent() { # up to 30 s for server+client readiness
  for _ in $(seq 1 30); do
    nomad node status 2>/dev/null | grep -q 'nomad-lab-node01' && return 0
    sleep 1
  done
  echo "GUARD FAIL: lab agent did not become ready in 30s"; exit 1
}
