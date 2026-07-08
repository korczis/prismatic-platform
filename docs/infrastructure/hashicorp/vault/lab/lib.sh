#!/usr/bin/env bash
# Vault LAB common environment + safety guards.
# FAKE secrets only. Guards refuse to run against anything that is not
# a local in-memory dev instance.
set -euo pipefail

export VAULT_ADDR="http://127.0.0.1:8200"
export LAB_ROOT_TOKEN="${LAB_ROOT_TOKEN:-lab-root-token-FAKE}"
LAB_RUNTIME_DIR="${LAB_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-/tmp}/vault-lab}"
mkdir -p "$LAB_RUNTIME_DIR" && chmod 700 "$LAB_RUNTIME_DIR"

lab_guard() {
  # 1) address must be loopback:8200
  [[ "$VAULT_ADDR" == "http://127.0.0.1:8200" ]] || { echo "GUARD FAIL: VAULT_ADDR=$VAULT_ADDR is not the lab address"; exit 1; }
  # 2) instance must be a dev server (in-memory storage) — a real Vault uses raft/file
  local stype
  stype=$(vault status -format=json 2>/dev/null | grep -oE '"storage_type": *"[a-z]+"' | grep -oE '[a-z]+"$' | tr -d '"') || { echo "GUARD FAIL: no vault reachable at $VAULT_ADDR"; exit 1; }
  [[ "$stype" == "inmem" ]] || { echo "GUARD FAIL: storage_type=$stype (expected inmem dev server) — REFUSING, this may be a real Vault"; exit 1; }
}

lab_login() { export VAULT_TOKEN="$LAB_ROOT_TOKEN"; }
