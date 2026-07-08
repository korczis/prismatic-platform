# Example only. Review before production use. (05-policy-model.md)
# Client: vault agent for Oban worker-only release

path "kv/data/prismatic/prod/prismatic_worker/*" {
  capabilities = ["read"]
}

# shared/phoenix holds the 4 fail-closed boot secrets the release demands at
# startup (MCP_TOKEN, JWT_SECRET, SECRET_KEY_BASE, LIVE_VIEW_SIGNING_SALT;
# runtime.exs, SEAL #1502). Discovered in Prompt 7 by booting the real
# prismatic_worker release — without this the worker cannot start at all.
path "kv/data/prismatic/prod/shared/phoenix" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/runtime" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/llm" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/osint/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/prod/prismatic_worker/*" {
  capabilities = ["list", "read"]
}
