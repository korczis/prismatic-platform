#!/usr/bin/env bash
# DEV Nomad service — common env + guards. Loopback only. Talks to the DEV
# Vault on :8210 and the DEV Nomad on :4646 (both persistent user services).
set -euo pipefail

export NOMAD_ADDR="http://127.0.0.1:4646"
export VAULT_ADDR="http://127.0.0.1:8210"
NOMAD_DATA_DIR="$HOME/.nomad-dev"
VAULT_KEYS="$HOME/.vault-dev/UNSEAL-KEYS-DEV.txt"

guard_endpoints() {
  [[ "$NOMAD_ADDR" == "http://127.0.0.1:4646" ]] || { echo "GUARD FAIL: NOMAD_ADDR"; exit 1; }
  [[ "$VAULT_ADDR" == "http://127.0.0.1:8210" ]] || { echo "GUARD FAIL: VAULT_ADDR"; exit 1; }
  [[ -z "${NOMAD_TOKEN:-}" ]] || { echo "GUARD FAIL: NOMAD_TOKEN set — refusing"; exit 1; }
  command -v nomad >/dev/null || { echo "BLOCKED: nomad CLI missing"; exit 2; }
  command -v vault >/dev/null || { echo "BLOCKED: vault CLI missing"; exit 2; }
}

guard_nomad_is_dev() {
  local nodes
  nodes=$(nomad node status 2>/dev/null || true)
  [[ -n "$nodes" ]] || { echo "GUARD FAIL: no nomad at $NOMAD_ADDR"; return 1; }
  grep -qE '\bdev\b.*nomad-dev-node01' <<<"$nodes" \
    || { echo "GUARD FAIL: agent at $NOMAD_ADDR is not nomad-dev-node01 — REFUSING"; exit 1; }
}

guard_vault_is_dev_raft() {
  local json
  json=$(vault status -format=json 2>/dev/null || true)
  grep -q '"storage_type": *"raft"' <<<"$json" \
    || { echo "GUARD FAIL: vault at $VAULT_ADDR not raft dev — REFUSING"; exit 1; }
}

vault_root_login() { export VAULT_TOKEN="$(grep -oE '"root_token": *"[^"]+"' "$VAULT_KEYS" | grep -oE '[^" ]+"$' | tr -d '"')"; }
