#!/usr/bin/env bash
# Derive LAB policies from the prod skeletons in ../policies/ (prod->lab sed),
# fmt-check them, and load them into the LAB dev server.
source "$(dirname "$0")/lib.sh"
lab_guard; lab_login

POLICY_DIR="$(dirname "$0")/../policies"
WORK="$LAB_RUNTIME_DIR/policies"; mkdir -p "$WORK"

for f in "$POLICY_DIR"/*.hcl; do
  name="$(basename "$f" .hcl)"
  sed -e 's|/prod/|/lab/|g' -e 's|REPLACE_ME_NODE_NAME|edge-lab-01|g' "$f" > "$WORK/$name.hcl"
  vault policy fmt "$WORK/$name.hcl" >/dev/null   # syntax gate
  labname="${name/-prod/-lab}"
  vault policy write "$labname" "$WORK/$name.hcl" >/dev/null
  echo "policy loaded: $labname"
done
vault policy list
