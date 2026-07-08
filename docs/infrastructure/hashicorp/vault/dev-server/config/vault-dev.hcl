# DEV/LAB Vault — persistent, user-level, raft storage. NOT production.
# Distinct from the inmem lab dev-server: this survives reboots and holds
# fake/dev-only secrets for Batch 2 (docs/.../vault/07-migration-backlog.md).
# Bind: loopback only. TLS: disabled on loopback for dev ergonomics — the
# production config (../../config/vault.example.hcl) enables TLS. This trade-off
# is acceptable ONLY because the listener never leaves 127.0.0.1 on a
# single-operator workstation (threat model TB1, accepted residual D7).

ui = true

# mlock kept on (node-01 has a 16G swapfile — swap is a leak vector).
# If the unprivileged user cannot mlock, the systemd unit grants CAP_IPC_LOCK.
disable_mlock = false

storage "raft" {
  path    = "REPLACE_ME_HOME/.vault-dev/data"
  node_id = "vault-dev-node01"
}

listener "tcp" {
  address     = "127.0.0.1:8210"   # 8210, NOT 8200 — never collide with the inmem lab
  tls_disable = true               # DEV ONLY, loopback only
}

api_addr     = "http://127.0.0.1:8210"
cluster_addr = "http://127.0.0.1:8211"

telemetry {
  prometheus_retention_time = "30s"
  disable_hostname          = true
}

# Audit device enabled post-init via CLI (bootstrap step), not here.
