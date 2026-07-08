#!/usr/bin/env bash
# DEV Vault (persistent raft) — common env + guards.
# Endpoint :8210 (NOT :8200 inmem lab, NOT production). FAKE/dev-only secrets.
set -euo pipefail

export VAULT_ADDR="http://127.0.0.1:8210"
DEV_DIR="$HOME/.vault-dev"
KEYS_FILE="$DEV_DIR/UNSEAL-KEYS-DEV.txt"   # DEV ONLY — dev threshold, never prod keys
mkdir -p "$DEV_DIR/data"

# Parse helpers — the init JSON is pretty-printed (key and value on separate
# lines), so single-line regexes miss. These read the dev key file robustly.
dev_unseal_key() { grep -A2 'unseal_keys_b64' "$KEYS_FILE" | grep -oE '[A-Za-z0-9+/]{40,}=' | head -1; }
dev_root_token() { grep -oE '"root_token": *"[^"]+"' "$KEYS_FILE" | grep -oE '[^" ]+"$' | tr -d '"'; }

guard_endpoint() {
  [[ "$VAULT_ADDR" == "http://127.0.0.1:8210" ]] || { echo "GUARD FAIL: VAULT_ADDR=$VAULT_ADDR not the dev endpoint"; exit 1; }
  command -v vault >/dev/null || { echo "BLOCKED: vault CLI missing"; exit 2; }
}

guard_is_raft_dev() {
  # This server must be raft (persistent dev), never inmem (lab) and never a
  # remote/production address (endpoint guard already pins loopback:8210).
  # `vault status` exits 2 when sealed/uninitialized; with pipefail that would
  # mask a perfectly reachable server. Capture JSON first, then parse.
  local json stype
  json=$(vault status -format=json 2>/dev/null || true)
  [[ -n "$json" ]] || { echo "GUARD FAIL: no vault at $VAULT_ADDR"; return 1; }
  stype=$(printf '%s' "$json" | grep -oE '"storage_type": *"[a-z]+"' | grep -oE '[a-z]+"$' | tr -d '"')
  [[ "$stype" == "raft" ]] || { echo "GUARD FAIL: storage=$stype != raft — refusing (wrong instance)"; exit 1; }
}
