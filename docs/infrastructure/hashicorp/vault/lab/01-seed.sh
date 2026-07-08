#!/usr/bin/env bash
# Seed the LAB dev server with FAKE data following 03-path-taxonomy.md.
# Every value is prefixed FAKE_ — no real secret may ever enter this script.
source "$(dirname "$0")/lib.sh"
lab_guard; lab_login

vault secrets enable -version=2 -path=kv kv 2>/dev/null || echo "kv/ already mounted"
vault secrets tune -max-lease-ttl=768h kv >/dev/null 2>&1 || true

vault kv put kv/prismatic/lab/shared/phoenix \
  secret_key_base="FAKE_secret_key_base_0000000000000000000000000000000000000000" \
  live_view_signing_salt="FAKE_salt_000000000000000000000000000000"

vault kv put kv/prismatic/lab/shared/search \
  meilisearch_api_key="FAKE_meilisearch_api_key_lab"

vault kv put kv/prismatic/lab/shared/llm \
  anthropic_api_key="FAKE_sk-ant-lab-not-real" \
  openai_api_key="FAKE_sk-lab-not-real" \
  openrouter_api_key="FAKE_sk-or-lab-not-real"

vault kv put kv/prismatic/lab/prismatic_web/app \
  example_web_secret="FAKE_web_only_value"

vault kv put kv/prismatic/lab/osint/isds \
  password="FAKE_isds_password" cert_password="FAKE_isds_cert_password"

vault kv put kv/infra/lab/postgresql/url \
  database_url="ecto://FAKE_USER:FAKE_PASS@localhost:5432/fake_lab_db"

echo "SEED OK: $(vault kv list -format=json kv/prismatic/lab/ | tr -d '[]" ' )"
