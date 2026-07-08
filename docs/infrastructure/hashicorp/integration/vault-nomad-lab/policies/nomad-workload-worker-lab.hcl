# LAB ONLY. Fake worker workload policy — least privilege:
# worker subtree + shared subtree, read-only. No web/api/crawler/edge/infra/prod.

path "kv/data/prismatic/lab/prismatic_worker/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/lab/prismatic_worker/*" {
  capabilities = ["list", "read"]
}

path "kv/data/prismatic/lab/shared/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/lab/shared/*" {
  capabilities = ["list", "read"]
}
