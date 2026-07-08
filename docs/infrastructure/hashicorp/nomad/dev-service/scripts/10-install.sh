#!/usr/bin/env bash
# Install the DEV Nomad agent as a user systemd service. Idempotent, no root.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoints
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ss -tln | grep -qE ':46(46|47|48)\s'; then
  guard_nomad_is_dev && { echo "nomad-dev already running"; exit 0; }
  echo "GUARD FAIL: nomad ports busy with a non-dev agent"; exit 1
fi

mkdir -p "$NOMAD_DATA_DIR/data"
sed "s|REPLACE_ME_HOME|$HOME|g" "$SRC/config/nomad-dev.hcl" > "$NOMAD_DATA_DIR/nomad-dev.hcl"
mkdir -p "$HOME/.config/systemd/user"
sed "s|REPLACE_ME_HOME|$HOME|g" "$SRC/systemd/nomad-dev.service" \
  > "$HOME/.config/systemd/user/nomad-dev.service"

systemctl --user daemon-reload
systemctl --user enable --now nomad-dev.service
for _ in $(seq 1 30); do nomad node status 2>/dev/null | grep -q nomad-dev-node01 && break; sleep 1; done
guard_nomad_is_dev
echo "nomad-dev running (dev, :4646). Next: 20-vault-setup.sh"
