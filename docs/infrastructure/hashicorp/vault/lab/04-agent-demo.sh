#!/usr/bin/env bash
# End-to-end proof of the Prismatic integration pattern (variant A) with FAKE data:
# approle (wrapped secret_id) -> vault agent -> rendered EnvironmentFile ->
# a systemd-run --user process reads the env. No running service is touched.
source "$(dirname "$0")/lib.sh"
lab_guard; lab_login
AGENT_DIR="$(cd "$(dirname "$0")/agent" && pwd)"

# 1) approle role bound to the web-lab policy (mirrors 04-auth-methods.md)
vault auth enable approle 2>/dev/null || true
vault write -f auth/approle/role/prismatic-app-lab \
  token_policies="prismatic-web-lab" token_ttl=1h token_max_ttl=4h \
  secret_id_num_uses=1 secret_id_ttl=10m >/dev/null

vault read -field=role_id auth/approle/role/prismatic-app-lab/role-id > "$LAB_RUNTIME_DIR/role_id"

# 2) response-wrapped secret_id (wrap TTL 120s), unwrapped out-of-band here;
#    prod flow: operator hands the wrapping token to the agent host.
WRAP_TOKEN=$(vault write -wrap-ttl=120s -field=wrapping_token -f auth/approle/role/prismatic-app-lab/secret-id)
VAULT_TOKEN="$WRAP_TOKEN" vault unwrap -field=secret_id > "$LAB_RUNTIME_DIR/secret_id"
chmod 600 "$LAB_RUNTIME_DIR/role_id" "$LAB_RUNTIME_DIR/secret_id"

# 3) agent run (renders once, exits) — agent must NOT get the root token
sed -e "s|LAB_RUNTIME_DIR|$LAB_RUNTIME_DIR|g" -e "s|AGENT_DIR|$AGENT_DIR|g" \
  "$AGENT_DIR/vault-agent-lab.hcl" > "$LAB_RUNTIME_DIR/agent.hcl"
(unset VAULT_TOKEN; vault agent -config="$LAB_RUNTIME_DIR/agent.hcl" -log-level=warn)

# 4) validate render + consumption by a transient systemd user unit
ENVF="$LAB_RUNTIME_DIR/prismatic-lab.env"
[[ -f "$ENVF" ]] || { echo "FAIL: env file not rendered"; exit 1; }
[[ "$(stat -c %a "$ENVF")" == "600" ]] || { echo "FAIL: env file perms $(stat -c %a "$ENVF") != 600"; exit 1; }
grep -q '^MEILISEARCH_API_KEY=FAKE_' "$ENVF" || { echo "FAIL: fake value missing"; exit 1; }

systemd-run --user --wait --quiet --collect \
  -p EnvironmentFile="$ENVF" \
  bash -c '[[ "$MEILISEARCH_API_KEY" == FAKE_* && -n "$SECRET_KEY_BASE" ]]' \
  && echo "PASS: transient unit consumed rendered env (values are FAKE_*)" \
  || { echo "FAIL: unit did not see env"; exit 1; }

# 5) secret_id file must be gone (remove_secret_id_file_after_reading)
[[ ! -f "$LAB_RUNTIME_DIR/secret_id" ]] && echo "PASS: secret_id consumed and removed" || { echo "FAIL: secret_id still on disk"; exit 1; }
echo "AGENT DEMO OK"
