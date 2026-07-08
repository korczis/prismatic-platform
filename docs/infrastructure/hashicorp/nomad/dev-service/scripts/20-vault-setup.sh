#!/usr/bin/env bash
# Configure the DEV Vault (:8210) to trust the DEV Nomad for workload identity:
# jwt-nomad auth mount ← Nomad JWKS, plus a worker role → prismatic-worker-dev policy.
# Requires nomad-dev running (JWKS endpoint) and the worker policy already loaded
# by ../../vault/dev-server/scripts/20-bootstrap.sh.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoints; guard_vault_is_dev_raft; guard_nomad_is_dev
vault_root_login

vault auth enable -path=jwt-nomad jwt 2>/dev/null || echo "jwt-nomad already enabled"
vault write auth/jwt-nomad/config \
  jwks_url="http://127.0.0.1:4646/.well-known/jwks.json" \
  jwt_supported_algs="RS256,EdDSA" \
  default_role="nomad-workloads-worker-dev" >/dev/null

vault write auth/jwt-nomad/role/nomad-workloads-worker-dev \
  role_type="jwt" \
  bound_audiences="vault.io" \
  user_claim="/nomad_job_id" \
  user_claim_json_pointer=true \
  claim_mappings="nomad_job_id=nomad_job_id" \
  claim_mappings="nomad_task=nomad_task" \
  token_type="service" \
  token_policies="prismatic-worker-dev" \
  token_period="30m" >/dev/null

echo "jwt-nomad configured; role nomad-workloads-worker-dev -> prismatic-worker-dev"
