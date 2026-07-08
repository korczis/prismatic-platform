# DEV Nomad agent — persistent, user-level, loopback. Wired to the persistent
# DEV Vault (:8210, ../../vault/dev-server/) via workload identity.
# LAB/DEV ONLY: ACL+TLS off, raw_exec on — acceptable because the API binds to
# 127.0.0.1 on a single-operator workstation (accepted residual D7).
# Distinct port set is not needed (only one Nomad exists), but node name + DC
# guard scripts against touching a foreign agent.

name       = "nomad-dev-node01"
datacenter = "dev"
region     = "dev"

data_dir  = "REPLACE_ME_HOME/.nomad-dev/data"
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
    dev     = "true"
    purpose = "prismatic-worker-dev-runtime"
  }
  reserved {
    # leave headroom: prismatic-platform.service (dev, port 4100) already runs here
    cpu    = 1000
    memory = 3072
  }

  # FINITE vault_retry (Prompt 5 finding F-I2): a denied/unavailable Vault read
  # must fail the alloc fast, not hang "pending" forever.
  template {
    vault_retry {
      attempts    = 3
      backoff     = "250ms"
      max_backoff = "2s"
    }
  }
}

plugin "raw_exec" {
  config { enabled = true }   # DEV ONLY — no isolation
}

vault {
  enabled               = true
  address               = "http://127.0.0.1:8210"   # the persistent DEV Vault
  jwt_auth_backend_path = "jwt-nomad"

  default_identity {
    aud = ["vault.io"]
    ttl = "1h"
  }
}

acl { enabled = false }   # DEV ONLY

telemetry {
  prometheus_metrics = true
  disable_hostname   = true
}

leave_on_interrupt   = true
leave_on_terminate   = true
disable_update_check = true
log_level            = "INFO"
