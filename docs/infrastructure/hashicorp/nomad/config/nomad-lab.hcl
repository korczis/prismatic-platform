# Nomad LAB agent config — single node, loopback only, no HashiStack assumptions.
# Written from scratch for the lab; deliberately NOT derived from
# nomad-config/nomad-dev.hcl (that file assumes Consul+Vault+Docker+/opt paths).
# LAB ONLY: ACL and TLS are off — acceptable solely because the API binds to
# loopback on a single-operator workstation. Production readiness requires
# R3 (ACL bootstrap + TLS) from 00-lab-design.md.

name       = "nomad-lab-node01"
datacenter = "lab"
region     = "lab"

# User-writable, no root, easy teardown (rm -rf ~/.nomad-lab)
data_dir = "REPLACE_ME_HOME/.nomad-lab/data"

bind_addr = "127.0.0.1"

# Nomad refuses to *default* advertise to localhost (multi-node safety);
# on a single-node loopback lab an explicit localhost advertise is correct.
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
    lab      = "true"          # scripts/lib.sh guard checks this
    purpose  = "nomad-lab-wedge"
  }
  reserved {
    cpu    = 500               # leave headroom for the running Prismatic dev stack
    memory = 2048
  }
}

# raw_exec: LAB ONLY. No isolation — the task runs as the agent's user.
# Fine for an echo job on a workstation; forbidden in production
# (production uses the exec driver with cgroup isolation, or docker).
plugin "raw_exec" {
  config {
    enabled = true
  }
}

# No consul stanza  — Consul is a NO/ONLY-IF decision (01-tool-fit-matrix.md).
# No vault stanza   — Vault integration is a future phase via workload identity
#                     (02-vault-integration-plan.md), not the legacy token flow.
# No docker plugin  — the lab workload does not need it; fewer moving parts.

telemetry {
  collection_interval        = "10s"
  disable_hostname           = true
  prometheus_metrics         = true
  publish_allocation_metrics = true
  publish_node_metrics       = true
}

acl {
  enabled = false   # LAB ONLY — see header note and R3
}

leave_on_interrupt   = true
leave_on_terminate   = true
disable_update_check = true
log_level            = "INFO"
