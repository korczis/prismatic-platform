# Example only. Review before production use. (05-policy-model.md)
# Client: GitLab CI deploy job (jwt auth, protected-branch bound claims)
# Deploy does NOT get runtime app secrets — the vault agent on the node reads those.

path "kv/data/prismatic/prod/ci/deploy/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/prod/ci/deploy/*" {
  capabilities = ["list", "read"]
}
