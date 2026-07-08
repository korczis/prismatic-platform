# LAB ONLY — DEPRECATED / NOT LOADED.
# This policy belongs to the LEGACY token-based Nomad->Vault integration
# (nomad server holds a Vault token and derives child tokens from a token
# role). That flow was REMOVED in Nomad >= 1.10; Nomad 2.0.3 uses workload
# identity (JWT) and the Nomad server needs NO Vault token whatsoever.
# Kept only as documentation of what NOT to build. See
# ../config/nomad-vault-lab.example.hcl and 01-architecture.md.

path "auth/token/create/nomad-cluster-lab" {
  capabilities = ["update"]
}

path "auth/token/roles/nomad-cluster-lab" {
  capabilities = ["read"]
}

path "sys/capabilities-self" {
  capabilities = ["update"]
}
