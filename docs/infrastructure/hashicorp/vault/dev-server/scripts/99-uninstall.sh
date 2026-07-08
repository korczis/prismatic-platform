#!/usr/bin/env bash
# Stop + remove the DEV Vault user service and ALL dev data. Reversible teardown.
set -uo pipefail
systemctl --user disable --now vault-dev.service 2>/dev/null && echo "service stopped+disabled" || echo "service not active"
rm -f "$HOME/.config/systemd/user/vault-dev.service"
systemctl --user daemon-reload 2>/dev/null || true
DEV_DIR="$HOME/.vault-dev"
case "$DEV_DIR" in
  "$HOME/.vault-dev") rm -rf "$DEV_DIR"; echo "removed $DEV_DIR" ;;
  *) echo "refusing to remove unexpected dir: $DEV_DIR"; exit 1 ;;
esac
