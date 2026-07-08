#!/usr/bin/env bash
# G5 ROLLBACK — remove the Nomad-managed worker workload and prove the host
# returns to its prior state WITHOUT disturbing the existing dev deployment
# (prismatic-platform.service on :4100) or the DEV Vault.
# Levels: --job (stop workload only) | --service (also stop nomad-dev) | default = --job
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoints
LEVEL="${1:---job}"

# snapshot what must survive rollback
BEFORE_PLATFORM=$(systemctl --user is-active prismatic-platform.service 2>/dev/null || echo unknown)
BEFORE_VAULT=$(systemctl --user is-active vault-dev.service 2>/dev/null || echo unknown)

# 1) always: stop the worker workload (never a wildcard purge)
if nomad node status 2>/dev/null | grep -q nomad-dev-node01; then
  nomad job stop -purge prismatic-worker-bootsmoke >/dev/null 2>&1 && echo "workload stopped+purged" || echo "workload not running"
fi

# 2) optional: stop the nomad-dev service itself
if [[ "$LEVEL" == "--service" ]]; then
  systemctl --user stop nomad-dev.service 2>/dev/null && echo "nomad-dev service stopped" || true
fi

# 3) verify blast radius: the existing deployment + Vault must be UNCHANGED
AFTER_PLATFORM=$(systemctl --user is-active prismatic-platform.service 2>/dev/null || echo unknown)
AFTER_VAULT=$(systemctl --user is-active vault-dev.service 2>/dev/null || echo unknown)
echo "prismatic-platform.service: $BEFORE_PLATFORM -> $AFTER_PLATFORM"
echo "vault-dev.service:          $BEFORE_VAULT -> $AFTER_VAULT"
[[ "$BEFORE_PLATFORM" == "$AFTER_PLATFORM" && "$BEFORE_VAULT" == "$AFTER_VAULT" ]] \
  && echo "ROLLBACK OK: workload removed, existing services untouched" \
  || { echo "ROLLBACK WARNING: an adjacent service changed state — investigate"; exit 1; }
