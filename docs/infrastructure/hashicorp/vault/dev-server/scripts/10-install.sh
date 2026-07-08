#!/usr/bin/env bash
# Render config + user systemd unit with the real $HOME, install and start.
# DEV ONLY. Idempotent. No root. Reversible via 99-uninstall.sh.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoint
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 1) render config into ~/.vault-dev (out of repo — never commit dev data)
sed "s|REPLACE_ME_HOME|$HOME|g" "$SRC/config/vault-dev.hcl" > "$DEV_DIR/vault-dev.hcl"
echo "config rendered: $DEV_DIR/vault-dev.hcl"

# 2) mlock caveat for USER systemd services: AmbientCapabilities is silently
#    ignored for --user units on most distros. Detect and fall back so the
#    service actually starts instead of crash-looping on mlock.
if ! setcap -v cap_ipc_lock+ep "$HOME/.local/bin/vault" >/dev/null 2>&1; then
  echo "NOTE: vault binary lacks cap_ipc_lock; user systemd cannot grant it."
  echo "      Falling back to disable_mlock=true for the DEV instance (dev-only,"
  echo "      loopback, fake data — swap-leak risk accepted for dev)."
  sed -i 's|disable_mlock = false|disable_mlock = true|' "$DEV_DIR/vault-dev.hcl"
fi

# 3) install user unit
mkdir -p "$HOME/.config/systemd/user"
sed "s|REPLACE_ME_HOME|$HOME|g" "$SRC/systemd/vault-dev.service" \
  > "$HOME/.config/systemd/user/vault-dev.service"
# drop AmbientCapabilities line if we fell back (avoids a noisy unit warning)
grep -q 'disable_mlock = true' "$DEV_DIR/vault-dev.hcl" && \
  sed -i '/AmbientCapabilities=CAP_IPC_LOCK/d' "$HOME/.config/systemd/user/vault-dev.service"

systemctl --user daemon-reload
systemctl --user enable --now vault-dev.service
# `vault status` exits non-zero while uninitialized/sealed — poll on reachability
# (any JSON with storage_type), not on exit code.
for _ in $(seq 1 15); do vault status -format=json 2>/dev/null | grep -q storage_type && break; sleep 1; done
guard_is_raft_dev
echo "vault-dev running (raft, :8210). Next: 20-bootstrap.sh"
