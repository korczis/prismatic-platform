#!/usr/bin/env bash
# Initialise (if needed), unseal, enable audit, mount kv, seed FAKE/dev secrets,
# load worker policies. DEV threshold 1/1 (single operator convenience) — the
# PRODUCTION runbook uses 5/3 (../../00-bootstrap-runbook.md §B). Keys land in
# ~/.vault-dev (mode 0600), OUTSIDE the repo, never committed.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
guard_endpoint; guard_is_raft_dev

# 1) init once (capture JSON first — `vault status` exits 2 when sealed, which
#    with pipefail would corrupt a piped grep test)
STATUS_JSON=$(vault status -format=json 2>/dev/null || true)
if printf '%s' "$STATUS_JSON" | grep -q '"initialized": *false'; then
  umask 077
  vault operator init -key-shares=1 -key-threshold=1 -format=json > "$KEYS_FILE"
  chmod 600 "$KEYS_FILE"
  echo "initialised (dev 1/1); keys in $KEYS_FILE (0600, dev-only)"
else
  echo "already initialised"
fi

UNSEAL=$(dev_unseal_key)
ROOT=$(dev_root_token)

# 2) unseal
if printf '%s' "$(vault status -format=json 2>/dev/null || true)" | grep -q '"sealed": *true'; then
  vault operator unseal "$UNSEAL" >/dev/null && echo "unsealed"
fi

export VAULT_TOKEN="$ROOT"

# 3) audit device (idempotent)
vault audit enable file file_path="$DEV_DIR/audit.log" 2>/dev/null && echo "audit enabled" || echo "audit already on"

# 4) kv-v2 + FAKE/dev seed (Batch 2 shape; values are dev-only, not real)
vault secrets enable -version=2 -path=kv kv 2>/dev/null || true
vault kv put kv/prismatic/dev/prismatic_worker/app \
  queue_token="dev_fake_queue_token" >/dev/null
vault kv put kv/prismatic/dev/shared/runtime \
  database_url="ecto://dev_user:dev_pass@127.0.0.1:5432/prismatic_dev" \
  redis_url="redis://127.0.0.1:6379/0" \
  ollama_base_url="http://127.0.0.1:11434" >/dev/null
vault kv put kv/prismatic/dev/shared/search \
  meilisearch_api_key="prismatic_search_key" >/dev/null   # matches incident I1 dev value
# The 4 fail-closed secrets the prismatic_worker release demands at boot
# (runtime.exs raises "required in production" — SEAL pillar #1502).
# Discovered empirically in Prompt 7 by booting the prod release; these are
# exactly what a Vault EnvironmentFile must provide for the worker to start.
vault kv put kv/prismatic/dev/shared/phoenix \
  mcp_token="dev_fake_mcp_token" \
  jwt_secret="dev_fake_jwt_secret" \
  secret_key_base="dev_fake_secret_key_base_0000000000000000000000000000000000000000000000000000000000000000" \
  live_view_signing_salt="dev_fake_salt_00000000000000000000000000000000" >/dev/null
echo "seeded dev secrets (worker/app, shared/runtime, shared/search, shared/phoenix[4 fail-closed])"

# 5) worker policies (reuse prod skeletons, prod->dev path rewrite)
POL="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../policies" && pwd)"
for f in prismatic-worker-prod prismatic-crawler-prod; do
  sed 's|/prod/|/dev/|g' "$POL/$f.hcl" | vault policy write "${f/-prod/-dev}" - >/dev/null
  echo "policy: ${f/-prod/-dev}"
done
echo "bootstrap done."
