#!/usr/bin/env bash
# Raft snapshot -> ~/.vault-dev/snapshots (dev backup drill rehearsal).
# Production adds age/GPG encryption + off-host copy (../../08-backup-restore-audit-monitoring.md).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoint; guard_is_raft_dev
[[ -f "$KEYS_FILE" ]] && export VAULT_TOKEN="$(dev_root_token)"
SNAP_DIR="$DEV_DIR/snapshots"; mkdir -p "$SNAP_DIR"
# no Date.now in scripts is a workflow constraint, not a shell one; date is fine here
OUT="$SNAP_DIR/vault-dev-$(date +%Y%m%d-%H%M%S).snap"
vault operator raft snapshot save "$OUT" && echo "snapshot: $OUT ($(stat -c %s "$OUT") bytes)"
ls -1t "$SNAP_DIR"/*.snap | tail -n +8 | xargs -r rm    # keep 7
