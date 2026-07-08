#!/usr/bin/env bash
# Full teardown of the DEV Nomad service. Does NOT touch the DEV Vault or the
# existing prismatic-platform.service. Reversible.
set -uo pipefail
export NOMAD_ADDR="http://127.0.0.1:4646"
# stop any lab workloads first (named only)
if nomad node status 2>/dev/null | grep -q nomad-dev-node01; then
  nomad job stop -purge prismatic-worker-bootsmoke >/dev/null 2>&1 || true
fi
systemctl --user disable --now nomad-dev.service 2>/dev/null && echo "nomad-dev stopped+disabled" || echo "not active"
rm -f "$HOME/.config/systemd/user/nomad-dev.service"
systemctl --user daemon-reload 2>/dev/null || true
DIR="$HOME/.nomad-dev"
case "$DIR" in
  "$HOME/.nomad-dev") rm -rf "$DIR"; echo "removed $DIR" ;;
  *) echo "refusing to remove unexpected dir: $DIR"; exit 1 ;;
esac
