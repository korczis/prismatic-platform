# Example only. Review before production use. (00-bootstrap-runbook.md §B)
# Single-node raft candidate for node-01. All values are placeholders.

ui = true

# mlock: preferred is granting the capability instead of disabling:
#   setcap cap_ipc_lock=+ep /usr/bin/vault
# Set disable_mlock = true ONLY if the platform cannot provide IPC_LOCK
# (then swap is the leak vector — node-01 has a 16G swapfile, so keep mlock).
# disable_mlock = false

storage "raft" {
  path    = "/var/lib/vault/raft"      # same disk as everything on node-01 -> backups are mandatory (threat T2)
  node_id = "REPLACE_ME_NODE_ID"       # e.g. node-01
}

listener "tcp" {
  address       = "127.0.0.1:8200"     # loopback only until the edge phase; NEVER 0.0.0.0 on this host
  tls_cert_file = "/etc/vault.d/tls/vault.crt"   # REPLACE_ME: offline-generated local CA
  tls_key_file  = "/etc/vault.d/tls/vault.key"
}

api_addr     = "https://REPLACE_ME_VAULT_FQDN:8200"   # e.g. https://127.0.0.1:8200 for loopback-only
cluster_addr = "https://REPLACE_ME_NODE_FQDN:8201"    # unused until multi-node, still required by raft

# Audit device is enabled via CLI after init (runbook step 6), not here:
#   vault audit enable file file_path=/var/log/vault/audit.log

telemetry {
  prometheus_retention_time = "30s"
  disable_hostname          = true
  # scrape endpoint: GET /v1/sys/metrics?format=prometheus (needs a token with sys/metrics read)
}
