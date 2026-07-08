# Example only. Review before production use. (05-policy-model.md)
# Client: future edge node (cert auth or approle, Tailscale-bound)
# NOTE: replace REPLACE_ME_NODE_NAME per node, or convert to a templated
# policy using identity entity aliases when edge onboarding is implemented.

path "kv/data/edge/prod/REPLACE_ME_NODE_NAME/*" {
  capabilities = ["read"]
}

path "kv/metadata/edge/prod/REPLACE_ME_NODE_NAME/*" {
  capabilities = ["list", "read"]
}
