#!/usr/bin/env bash
# Cleanup — ONLY lab jobs, ONLY lab agents, ONLY output/ and lab data dir.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# path guard (mandatory)
case "$LAB_DIR" in
  */docs/infrastructure/hashicorp/integration/vault-nomad-lab) ;;
  *) echo "Refusing cleanup outside expected lab dir: $LAB_DIR"; exit 1 ;;
esac

export VAULT_ADDR="http://127.0.0.1:8200"
export NOMAD_ADDR="http://127.0.0.1:4646"
OUTPUT_DIR="$LAB_DIR/output"
LAB_DATA_DIR="$HOME/.vault-nomad-lab"

# stop ONLY our named lab jobs (never a wildcard purge)
if nomad node status 2>/dev/null | grep -q 'nomad-vault-lab-node01'; then
  for j in vault-template-worker-lab vault-template-file-lab vault-template-negative-lab; do
    nomad job stop -purge "$j" >/dev/null 2>&1 && echo "job purged: $j" || true
  done
fi

# stop ONLY agents started by this lab (pid files + anchored patterns)
for pidf in "$OUTPUT_DIR/nomad-vault-lab.pid" "$OUTPUT_DIR/vault-lab.pid"; do
  [[ -f "$pidf" ]] && kill "$(cat "$pidf")" 2>/dev/null && echo "stopped: $(basename "$pidf")" || true
done
pkill -f "^nomad agent -config=$OUTPUT_DIR" 2>/dev/null || true
sleep 1

# wipe ONLY output/ and the lab data dir
find "$OUTPUT_DIR" -type f -exec shred -u {} \; 2>/dev/null || true
rm -rf "$OUTPUT_DIR"; mkdir -p "$OUTPUT_DIR"
rm -rf "$LAB_DATA_DIR"
echo "cleaned: output/ and $LAB_DATA_DIR"
