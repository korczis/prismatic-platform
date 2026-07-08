# Example only. Review before production use. (05-policy-model.md)
# Client: vault agent for prismatic_web release (approle: prismatic-app-prod)
# Read-only. App NEVER writes to Vault.

path "kv/data/prismatic/prod/prismatic_web/*" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/phoenix" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/llm" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/search" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/prod/prismatic_web/*" {
  capabilities = ["list", "read"]
}
