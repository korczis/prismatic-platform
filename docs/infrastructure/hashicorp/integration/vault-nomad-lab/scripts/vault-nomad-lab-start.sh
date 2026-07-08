#!/usr/bin/env bash
# Start Vault dev server (if not running) + Nomad lab agent with Vault WI config.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_env

# 1) Vault: reuse a running LAB instance, else start dev server
if vault status >/dev/null 2>&1; then
  guard_vault_is_lab
  echo "Vault: already running (lab, inmem)"
else
  nohup vault server -dev -dev-listen-address=127.0.0.1:8200 \
    -dev-root-token-id="$LAB_ROOT_TOKEN" \
    > "$OUTPUT_DIR/vault-lab.log" 2>&1 &
  echo $! > "$OUTPUT_DIR/vault-lab.pid"
  for _ in $(seq 1 15); do vault status >/dev/null 2>&1 && break; sleep 1; done
  guard_vault_is_lab
  echo "Vault: started (dev, inmem, loopback)"
fi

# 2) Nomad: refuse foreign agents / busy ports
if ss -tln | grep -qE ':46(46|47|48)\s'; then
  guard_nomad_is_lab && { echo "Nomad: integration lab agent already running"; exit 0; }
  echo "GUARD FAIL: ports 4646-4648 busy with a non-lab agent"; exit 1
fi

sed "s|REPLACE_ME_LAB_DATA_DIR|$LAB_DATA_DIR/data|" \
  "$LAB_DIR/config/nomad-vault-lab.example.hcl" > "$OUTPUT_DIR/nomad-vault-lab.hcl"
mkdir -p "$LAB_DATA_DIR/data"

nohup nomad agent -config="$OUTPUT_DIR/nomad-vault-lab.hcl" \
  > "$OUTPUT_DIR/nomad-vault-lab.log" 2>&1 &
echo $! > "$OUTPUT_DIR/nomad-vault-lab.pid"

for _ in $(seq 1 30); do
  nomad node status 2>/dev/null | grep -q 'nomad-vault-lab-node01' && break
  sleep 1
done
guard_nomad_is_lab

echo "VAULT + NOMAD LAB ONLY"
echo "Vault: http://127.0.0.1:8200 ok"
echo "Nomad: http://127.0.0.1:4646 ok"
echo "Nomad Vault integration config: generated ($OUTPUT_DIR/nomad-vault-lab.hcl)"
echo "Next: run vault-nomad-lab-bootstrap.sh, then vault-nomad-lab-run-jobs.sh"
