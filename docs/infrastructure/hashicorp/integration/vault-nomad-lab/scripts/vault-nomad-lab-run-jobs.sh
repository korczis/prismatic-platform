#!/usr/bin/env bash
# Validate + run the three lab jobs. Prints job names only, never secret values.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_env; guard_vault_is_lab; guard_nomad_is_lab

for j in vault-template-worker vault-template-file vault-template-negative; do
  spec="$LAB_DIR/jobs/$j.nomad.hcl"
  echo "== validate: $j"
  nomad job validate "$spec"
  echo "== run: $j"
  # negative job: run detached; its allocation is expected to fail
  nomad job run -detach "$spec" >/dev/null
done

sleep 2
for j in vault-template-worker-lab vault-template-file-lab vault-template-negative-lab; do
  nomad job status -json "$j" > "$OUTPUT_DIR/$j.status.json" 2>/dev/null || true
  echo "status saved: output/$j.status.json"
done
