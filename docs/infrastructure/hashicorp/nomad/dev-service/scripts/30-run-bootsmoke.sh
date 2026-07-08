#!/usr/bin/env bash
# Run the REAL prismatic_worker prod release under Nomad as a bounded boot-smoke,
# pulling the 4 fail-closed secrets from the DEV Vault via workload identity.
# Proves the full G4 chain end-to-end. Never prints secret values.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoints; guard_vault_is_dev_raft; guard_nomad_is_dev
JOB="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/jobs/prismatic-worker-bootsmoke.nomad.hcl"

# locate the G2 worker release bin (worktree build)
BIN=$(ls -1 "$HOME"/dev/prismatic-worktrees/*/_build/prod/rel/prismatic_worker/bin/prismatic_worker 2>/dev/null | head -1)
[[ -x "$BIN" ]] || { echo "FAIL: prismatic_worker release bin not found (build G2 first)"; exit 1; }
echo "worker bin: $BIN"

nomad job validate -var="worker_bin=$BIN" "$JOB"
nomad job run -detach -var="worker_bin=$BIN" "$JOB" >/dev/null

for _ in $(seq 1 60); do
  [[ "$(nomad job status -short prismatic-worker-bootsmoke | awk '/^Status/{print $3}')" == "dead" ]] && break; sleep 2
done
A=$(nomad job status prismatic-worker-bootsmoke | awk '/^Allocations/{f=1;next} f&&/^[0-9a-f]{8}/{print $1; exit}')
[[ -n "$A" ]] || { echo "FAIL: no allocation"; exit 1; }

LOG=$(nomad alloc logs "$A" boot-smoke 2>/dev/null; nomad alloc logs -stderr "$A" boot-smoke 2>/dev/null)
if grep -q 'BOOT_OK' <<<"$LOG" && grep -q 'web_absent=true' <<<"$LOG"; then
  echo "PASS: real prismatic_worker release booted under Nomad with Vault-injected secrets"
  grep -o 'BOOT_OK.*' <<<"$LOG" | head -1
else
  echo "FAIL: boot smoke did not confirm"; echo "$LOG" | tail -15; exit 1
fi

# leak scan: no fake secret value in alloc logs
leak=0
for n in dev_fake_mcp_token dev_fake_jwt_secret dev_fake_secret_key_base; do
  grep -q "$n" <<<"$LOG" && { echo "SECRET LEAK: $n in logs"; leak=1; }
done
[[ "$leak" == "0" ]] && echo "PASS: no secret values in worker logs"
