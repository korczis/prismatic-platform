#!/usr/bin/env bash
# Vault+Nomad integration LAB — common env + guards (rule 16: every script
# guards against remote endpoints). FAKE secrets only.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OUTPUT_DIR="$LAB_DIR/output"
LAB_DATA_DIR="$HOME/.vault-nomad-lab"
mkdir -p "$OUTPUT_DIR" "$LAB_DATA_DIR"

# Hard-pinned lab endpoints (rules 6+7). Foreign values are ignored, not honored.
export VAULT_ADDR="http://127.0.0.1:8200"
export NOMAD_ADDR="http://127.0.0.1:4646"
export LAB_ROOT_TOKEN="lab-root-token-FAKE"   # dev-server only; never a real credential

guard_env() {
  [[ "$VAULT_ADDR" == "http://127.0.0.1:8200" ]] || { echo "GUARD FAIL: VAULT_ADDR"; exit 1; }
  [[ "$NOMAD_ADDR" == "http://127.0.0.1:4646" ]] || { echo "GUARD FAIL: NOMAD_ADDR"; exit 1; }
  [[ -z "${NOMAD_TOKEN:-}" ]] || { echo "GUARD FAIL: NOMAD_TOKEN is set — refusing"; exit 1; }
  command -v vault >/dev/null || { echo "BLOCKED: vault CLI missing"; exit 2; }
  command -v nomad >/dev/null || { echo "BLOCKED: nomad CLI missing"; exit 2; }
}

guard_vault_is_lab() {
  local stype
  stype=$(vault status -format=json 2>/dev/null | grep -oE '"storage_type": *"[a-z]+"' | grep -oE '[a-z]+"$' | tr -d '"') \
    || { echo "GUARD FAIL: no vault at $VAULT_ADDR"; return 1; }
  [[ "$stype" == "inmem" ]] || { echo "GUARD FAIL: vault storage=$stype != inmem — NOT a lab instance, REFUSING"; exit 1; }
}

guard_nomad_is_lab() {
  local nodes
  nodes=$(nomad node status 2>/dev/null) || { echo "GUARD FAIL: no nomad at $NOMAD_ADDR"; return 1; }
  grep -qE '\blab\b.*\bnomad-vault-lab-node01\b' <<<"$nodes" \
    || { echo "GUARD FAIL: nomad at $NOMAD_ADDR is not the integration lab agent, REFUSING"; exit 1; }
}

vault_login_lab() { export VAULT_TOKEN="$LAB_ROOT_TOKEN"; }
