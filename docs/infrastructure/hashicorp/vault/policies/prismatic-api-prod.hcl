# Example only. Review before production use. (05-policy-model.md)
# Client: vault agent for prismatic_api release

path "kv/data/prismatic/prod/prismatic_api/*" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/phoenix" {
  capabilities = ["read"]
}

path "kv/data/prismatic/prod/shared/llm" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/prod/prismatic_api/*" {
  capabilities = ["list", "read"]
}
