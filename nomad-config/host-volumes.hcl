# Nomad Client Host Volume Configuration for Prismatic Platform
# This file should be included in your Nomad agent configuration

client {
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
}

# Optional: Configure log rotation
log_rotate_bytes = 1024
log_rotate_duration = "24h"
log_rotate_max_files = 10