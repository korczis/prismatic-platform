#!/usr/bin/env bash
# Unseal after a reboot/restart. DEV convenience — reads the dev key file.
# Production NEVER stores unseal keys on the same host (../../00-bootstrap-runbook.md).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoint; guard_is_raft_dev
[[ -f "$KEYS_FILE" ]] || { echo "no dev key file — run 20-bootstrap.sh"; exit 1; }
if printf '%s' "$(vault status -format=json 2>/dev/null || true)" | grep -q '"sealed": *true'; then
  UNSEAL=$(dev_unseal_key)
  vault operator unseal "$UNSEAL" >/dev/null && echo "unsealed"
else
  echo "already unsealed"
fi
