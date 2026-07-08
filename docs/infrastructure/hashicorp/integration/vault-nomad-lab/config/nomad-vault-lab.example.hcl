# LAB ONLY. Localhost only. No production use.
# Nomad agent (server+client) with Vault WORKLOAD IDENTITY integration.
#
# NOTE ON THE LEGACY FLOW: the token-based integration
# (vault { token = "..."; create_from_role = "..." }) was REMOVED in
# Nomad >= 1.10; Nomad 2.0.3 (this lab) supports only workload identity.
# The Nomad server therefore needs NO Vault token at all — each task gets
# a signed JWT which Vault's auth/jwt-nomad mount exchanges for a task token.
# (VERIFY result: confirmed empirically by this lab run — see 04-findings.md.)

name       = "nomad-vault-lab-node01"
datacenter = "lab"
region     = "lab"

data_dir  = "REPLACE_ME_LAB_DATA_DIR"
bind_addr = "127.0.0.1"

advertise {
  http = "127.0.0.1"
  rpc  = "127.0.0.1"
  serf = "127.0.0.1"
}

ports {
  http = 4646
  rpc  = 4647
  serf = 4648
}

server {
  enabled          = true
  bootstrap_expect = 1
}

client {
  enabled = true
  meta {
    lab     = "true"
    purpose = "vault-nomad-integration-lab"
  }

  # FINDING (this lab): Nomad's default is to retry denied Vault reads
  # indefinitely — a policy mistake then looks like a hung deployment
  # (alloc pending, event "Missing: vault.read(...)"), not an error.
  # Finite retries make template permission failures fail fast and loud.
  template {
    vault_retry {
      attempts    = 3
      backoff     = "250ms"
      max_backoff = "2s"
    }
  }
}

plugin "raw_exec" {
  config { enabled = true }   # LAB ONLY — no isolation
}

vault {
  enabled = true
  address = "http://127.0.0.1:8200"

  # JWT auth mount in Vault that trusts this Nomad's JWKS endpoint
  # (http://127.0.0.1:4646/.well-known/jwks.json)
  jwt_auth_backend_path = "jwt-nomad"

  default_identity {
    aud = ["vault.io"]
    ttl = "1h"
  }
}

acl { enabled = false }        # LAB ONLY

telemetry {
  prometheus_metrics = true
  disable_hostname   = true
}

leave_on_interrupt   = true
leave_on_terminate   = true
disable_update_check = true
log_level            = "INFO"
