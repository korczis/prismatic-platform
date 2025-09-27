# Nomad Development Configuration for Prismatic Platform
# This is a complete Nomad agent configuration for local development

# Basic configuration
datacenter = "dc1"
data_dir   = "/opt/nomad/data"
log_level  = "INFO"
log_file   = "/opt/nomad/data/logs/nomad.log"

# Server configuration (for dev mode)
server {
  enabled          = true
  bootstrap_expect = 1

  # Job garbage collection
  job_gc_threshold = "4h"
  eval_gc_threshold = "1h"
  deployment_gc_threshold = "4h"
}

# Client configuration
client {
  enabled = true

  # Host volumes for persistent storage
  host_volume "postgresql-data" {
    path      = "/opt/nomad/data/volumes/postgresql-data"
    read_only = false
  }

  host_volume "meilisearch-data" {
    path      = "/opt/nomad/data/volumes/meilisearch-data"
    read_only = false
  }

  host_volume "redis-data" {
    path      = "/opt/nomad/data/volumes/redis-data"
    read_only = false
  }

  host_volume "backup-storage" {
    path      = "/opt/nomad/data/backups"
    read_only = false
  }

  host_volume "logs" {
    path      = "/opt/nomad/data/logs"
    read_only = false
  }

  # Resource limits (adjust based on your machine)
  reserved {
    cpu            = 100
    memory         = 256
    disk           = 1024
  }

  # Node metadata
  meta {
    environment = "development"
    purpose     = "prismatic-platform"
  }
}

# Plugin configuration
plugin "docker" {
  config {
    enabled = true

    # Docker daemon configuration
    endpoint = "unix:///var/run/docker.sock"

    # Security settings
    allow_privileged = false
    allow_caps       = ["audit_write", "chown", "dac_override", "fowner", "fsetid", "kill", "mknod", "net_bind_service", "setfcap", "setgid", "setpcap", "setuid", "sys_chroot"]

    # Resource limits
    gc {
      image       = true
      image_delay = "3m"
      container   = true
      dangling_containers {
        enabled        = true
        dry_run        = false
        period         = "5m"
        creation_grace = "5m"
      }
    }

    # Volume configuration
    volumes {
      enabled      = true
      selinuxlabel = "z"
    }

    # Pull activity timeout
    pull_activity_timeout = "10m"
  }
}

# Consul integration (optional)
consul {
  address             = "127.0.0.1:8500"
  server_service_name = "nomad"
  client_service_name = "nomad-client"
  auto_advertise      = true
  server_auto_join    = true
  client_auto_join    = true
}

# Vault integration (optional)
vault {
  enabled = true
  address = "http://127.0.0.1:8200"

  # Task token settings
  task_token_ttl = "1h"
  create_from_role = "nomad-cluster"
}

# UI configuration
ui {
  enabled = true

  # Consul and Vault UI links
  consul {
    ui_url = "http://localhost:8500/ui"
  }

  vault {
    ui_url = "http://localhost:8200/ui"
  }
}

# ACL configuration (for production, keep disabled for dev)
acl {
  enabled = false
}

# TLS configuration (disabled for development)
tls {
  http = false
  rpc  = false
}

# Telemetry configuration
telemetry {
  collection_interval = "1s"
  disable_hostname    = true
  prometheus_metrics  = true
  publish_allocation_metrics = true
  publish_node_metrics       = true
}

# Ports configuration
ports {
  http = 4646
  rpc  = 4647
  serf = 4648
}

# Bind configuration
bind_addr = "127.0.0.1"

# Leave on terminate (for development)
leave_on_interrupt = true
leave_on_terminate = true

# Disable update checks
disable_update_check = true