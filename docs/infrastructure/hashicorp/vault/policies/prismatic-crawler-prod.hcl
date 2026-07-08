# Example only. Review before production use. (05-policy-model.md)
# Client: crawler batch jobs (approle now, Nomad workload identity later)
# Narrowest set: OSINT provider keys only. No phoenix/db/billing access.

path "kv/data/prismatic/prod/osint/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/prod/osint/*" {
  capabilities = ["list", "read"]
}
