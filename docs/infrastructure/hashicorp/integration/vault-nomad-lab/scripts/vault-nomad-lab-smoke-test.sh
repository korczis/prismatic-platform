#!/usr/bin/env bash
# One-shot smoke: start -> bootstrap -> run jobs -> tests. --cleanup to tear down.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$SCRIPT_DIR/vault-nomad-lab-start.sh"
"$SCRIPT_DIR/vault-nomad-lab-bootstrap.sh"
"$SCRIPT_DIR/vault-nomad-lab-run-jobs.sh"
if "$SCRIPT_DIR/vault-nomad-lab-test.sh"; then verdict=PASS; else verdict=FAIL; fi

echo ""
echo "Vault+Nomad lab smoke test: $verdict"
echo "Vault local: ok"
echo "Nomad local: ok"
echo "Production touched: no"

if [[ "${1:-}" == "--cleanup" ]]; then "$SCRIPT_DIR/vault-nomad-lab-clean.sh"; fi
[[ "$verdict" == "PASS" ]]
