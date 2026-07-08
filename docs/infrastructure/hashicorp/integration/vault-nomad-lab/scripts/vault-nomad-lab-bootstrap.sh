#!/usr/bin/env bash
# Bootstrap Vault side of the integration: fake secrets, workload policies,
# JWT auth mount trusting Nomad's JWKS, per-workload JWT roles.
# WORKLOAD IDENTITY flow — the Nomad server gets NO Vault token (the legacy
# token/create_from_role flow is removed in Nomad 2.x). output/nomad-vault-token.env
# is therefore intentionally absent; a marker file documents this.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_env; guard_vault_is_lab; vault_login_lab

# 1) kv-v2 mount
vault secrets enable -version=2 -path=kv kv 2>/dev/null || echo "kv/ already mounted"

# 2) FAKE seed data (values deliberately match the leak-scan corpus)
vault kv put kv/prismatic/lab/prismatic_worker/app \
  queue_token="fake_lab_secret_queue_token_123" >/dev/null
vault kv put kv/prismatic/lab/shared/runtime \
  database_url="ecto://fake_user:fake_password@127.0.0.1:5432/fake_lab_db" \
  redis_url="redis://:fake_password@127.0.0.1:6379/9" \
  ollama_base_url="http://127.0.0.1:11434" >/dev/null
vault kv put kv/prismatic/lab/negative_test/benign \
  ok="fake_lab_benign_value" >/dev/null
echo "seeded: prismatic_worker/app, shared/runtime, negative_test/benign (FAKE)"

# 3) workload policies (nomad-server-lab.hcl is legacy documentation — NOT loaded)
vault policy write nomad-workload-worker-lab   "$LAB_DIR/policies/nomad-workload-worker-lab.hcl"   >/dev/null
vault policy write nomad-workload-negative-lab "$LAB_DIR/policies/nomad-workload-negative-lab.hcl" >/dev/null
echo "policies loaded: nomad-workload-worker-lab, nomad-workload-negative-lab"

# 4) JWT auth mount trusting Nomad's JWKS endpoint (Nomad must be running)
vault auth enable -path=jwt-nomad jwt 2>/dev/null || echo "jwt-nomad already enabled"
vault write auth/jwt-nomad/config \
  jwks_url="http://127.0.0.1:4646/.well-known/jwks.json" \
  jwt_supported_algs="RS256,EdDSA" \
  default_role="nomad-workloads-worker-lab" >/dev/null
echo "jwt-nomad configured against Nomad JWKS"

# 5) per-workload JWT roles (least privilege: role -> single policy)
for pair in "nomad-workloads-worker-lab:nomad-workload-worker-lab" \
            "nomad-workloads-negative-lab:nomad-workload-negative-lab"; do
  role="${pair%%:*}"; pol="${pair##*:}"
  vault write "auth/jwt-nomad/role/$role" \
    role_type="jwt" \
    bound_audiences="vault.io" \
    user_claim="/nomad_job_id" \
    user_claim_json_pointer=true \
    claim_mappings="nomad_namespace=nomad_namespace" \
    claim_mappings="nomad_job_id=nomad_job_id" \
    claim_mappings="nomad_task=nomad_task" \
    token_type="service" \
    token_policies="$pol" \
    token_period="30m" \
    token_explicit_max_ttl=0 >/dev/null
  echo "jwt role: $role -> policy $pol"
done

cat > "$OUTPUT_DIR/nomad-vault-token.env" <<'EOF'
# Intentionally empty: Nomad 2.x workload identity needs NO server Vault token.
# The legacy token/create_from_role flow is removed. See 01-architecture.md.
EOF
echo "bootstrap done (workload identity — no server token exists by design)"
