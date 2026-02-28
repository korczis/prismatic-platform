variable "datacenter" {
  description = "The datacenter where to deploy PostgreSQL"
  type        = string
  default     = "dc1"
}

variable "region" {
  description = "The region where to deploy PostgreSQL"
  type        = string
  default     = "global"
}

variable "namespace" {
  description = "The namespace where to deploy PostgreSQL"
  type        = string
  default     = "default"
}

variable "postgres_version" {
  description = "PostgreSQL version to deploy"
  type        = string
  default     = "15"
}

variable "postgres_user" {
  description = "PostgreSQL username"
  type        = string
  default     = "prismatic"
}

variable "postgres_password" {
  description = "PostgreSQL password"
  type        = string
  default     = ***REMOVED***
  sensitive   = true
}

variable "postgres_db" {
  description = "PostgreSQL database name"
  type        = string
  default     = "prismatic_dev"
}

variable "data_path" {
  description = "Host path for persistent data storage"
  type        = string
  default     = "/opt/nomad/data/postgresql"
}

job "postgresql" {
  datacenters = [var.datacenter]
  region      = var.region
  namespace   = var.namespace
  type        = "service"

  constraint {
    attribute = "${attr.kernel.name}"
    value     = "linux"
  }

  # Ensure only one instance runs at a time for data consistency
  constraint {
    operator  = "distinct_hosts"
    value     = "true"
  }

  update {
    max_parallel      = 1
    min_healthy_time  = "10s"
    healthy_deadline  = "5m"
    progress_deadline = "10m"
    auto_revert       = true
    canary            = 0
  }

  migrate {
    max_parallel     = 1
    health_check     = "checks"
    min_healthy_time = "10s"
    healthy_deadline = "5m"
  }

  group "postgresql" {
    count = 1

    restart {
      attempts = 3
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    # Persistent storage for database files
    volume "postgresql-data" {
      type            = "host"
      source          = "postgresql-data"
      read_only       = false
      attachment_mode = "file-system"
      access_mode     = "single-node-writer"
    }

    network {
      port "postgres" {
        static = 5432
        to     = 5432
      }
    }

    service {
      name = "postgresql"
      port = "postgres"
      tags = [
        "database",
        "postgresql",
        "prismatic",
        "version-${var.postgres_version}"
      ]

      check {
        type     = "tcp"
        interval = "10s"
        timeout  = "3s"
      }

      check {
        type     = "script"
        name     = "postgresql-ready"
        command  = "/bin/sh"
        args     = ["-c", "pg_isready -h localhost -p 5432 -U ${var.postgres_user}"]
        interval = "30s"
        timeout  = "5s"
      }

      meta {
        version     = var.postgres_version
        environment = "development"
        purpose     = "prismatic-storage"
      }
    }

    task "postgres" {
      driver = "docker"

      volume_mount {
        volume      = "postgresql-data"
        destination = "/var/lib/postgresql/data"
        read_only   = false
      }

      config {
        image = "postgres:${var.postgres_version}-alpine"
        ports = ["postgres"]

        # Additional PostgreSQL configuration
        args = [
          "postgres",
          "-c", "max_connections=200",
          "-c", "shared_buffers=256MB",
          "-c", "effective_cache_size=1GB",
          "-c", "maintenance_work_mem=64MB",
          "-c", "checkpoint_completion_target=0.9",
          "-c", "wal_buffers=16MB",
          "-c", "default_statistics_target=100",
          "-c", "random_page_cost=1.1",
          "-c", "effective_io_concurrency=200",
          "-c", "work_mem=4MB",
          "-c", "min_wal_size=1GB",
          "-c", "max_wal_size=4GB",
          "-c", "log_statement=mod",
          "-c", "log_duration=on",
          "-c", "log_min_duration_statement=1000"
        ]

        volumes = [
          "local/init.sql:/docker-entrypoint-initdb.d/10-init.sql",
          "local/postgresql.conf:/usr/local/share/postgresql/postgresql.conf.sample"
        ]

        # Enable connection from host network
        network_mode = "host"
      }

      # Environment variables
      env {
        POSTGRES_DB       = var.postgres_db
        POSTGRES_USER     = var.postgres_user
        POSTGRES_PASSWORD = var.postgres_password
        PGDATA           = "/var/lib/postgresql/data/pgdata"
        POSTGRES_INITDB_ARGS = "--encoding=UTF8 --locale=C"
      }

      # Database initialization script
      template {
        data = <<EOF
-- PostgreSQL initialization script for Prismatic Platform
-- This script sets up the initial database structure and users

-- Ensure database exists
SELECT 'CREATE DATABASE ${var.postgres_db}'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${var.postgres_db}');

-- Grant all privileges to the prismatic user
GRANT ALL PRIVILEGES ON DATABASE ${var.postgres_db} TO ${var.postgres_user};

-- Create additional users if needed
-- CREATE USER readonly_user WITH PASSWORD 'readonly_password';
-- GRANT CONNECT ON DATABASE ${var.postgres_db} TO readonly_user;

-- Create extensions that might be useful
\c ${var.postgres_db}

-- UUID extension for generating UUIDs
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Full text search extensions
CREATE EXTENSION IF NOT EXISTS "pg_trgm";
CREATE EXTENSION IF NOT EXISTS "unaccent";

-- JSON processing extensions
CREATE EXTENSION IF NOT EXISTS "btree_gin";

-- Performance monitoring
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

-- Log successful initialization
\echo 'PostgreSQL initialization completed successfully'
EOF
        destination = "local/init.sql"
        change_mode = "restart"
      }

      # PostgreSQL configuration template
      template {
        data = <<EOF
# PostgreSQL configuration for Prismatic Platform
# Optimized for development workloads

# Connection settings
listen_addresses = '*'
port = 5432
max_connections = 200

# Memory settings
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
work_mem = 4MB

# WAL settings
wal_buffers = 16MB
min_wal_size = 1GB
max_wal_size = 4GB
checkpoint_completion_target = 0.9

# Query planner settings
random_page_cost = 1.1
effective_io_concurrency = 200
default_statistics_target = 100

# Logging settings
log_statement = 'mod'
log_duration = on
log_min_duration_statement = 1000
log_line_prefix = '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h '
log_timezone = 'UTC'

# Client connection defaults
datestyle = 'iso, mdy'
timezone = 'UTC'
lc_messages = 'en_US.utf8'
lc_monetary = 'en_US.utf8'
lc_numeric = 'en_US.utf8'
lc_time = 'en_US.utf8'
default_text_search_config = 'pg_catalog.english'
EOF
        destination = "local/postgresql.conf"
        change_mode = "restart"
      }

      # Backup script
      template {
        data = <<EOF
#!/bin/bash
# PostgreSQL backup script for Prismatic Platform

set -e

BACKUP_DIR="/var/lib/postgresql/backups"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/prismatic_backup_$DATE.sql"

# Create backup directory if it doesn't exist
mkdir -p "$BACKUP_DIR"

# Create backup
echo "Creating backup: $BACKUP_FILE"
pg_dump -U ${var.postgres_user} -h localhost -d ${var.postgres_db} > "$BACKUP_FILE"

# Compress backup
gzip "$BACKUP_FILE"

# Clean up old backups (keep last 7 days)
find "$BACKUP_DIR" -name "*.sql.gz" -mtime +7 -delete

echo "Backup completed: $BACKUP_FILE.gz"
EOF
        destination = "local/backup.sh"
        perms       = "755"
      }

      # Health check script
      template {
        data = <<EOF
#!/bin/bash
# PostgreSQL health check script

# Check if PostgreSQL is ready to accept connections
pg_isready -h localhost -p 5432 -U ${var.postgres_user}

if [ $? -eq 0 ]; then
    echo "PostgreSQL is healthy"
    exit 0
else
    echo "PostgreSQL is not ready"
    exit 1
fi
EOF
        destination = "local/health_check.sh"
        perms       = "755"
      }

      resources {
        cpu    = 1000  # 1 CPU core
        memory = 1024  # 1GB RAM
      }

      # Lifecycle hooks
      lifecycle {
        hook    = "prestart"
        sidecar = false
      }

      # Kill signal for graceful shutdown
      kill_signal = "SIGTERM"
      kill_timeout = "30s"
    }

    # Optional: Log shipping sidecar
    task "postgres-logs" {
      driver = "docker"
      lifecycle {
        hook    = "poststart"
        sidecar = true
      }

      config {
        image = "fluent/fluent-bit:2.0"
        volumes = [
          "local/fluent-bit-postgres.conf:/fluent-bit/etc/fluent-bit.conf"
        ]
      }

      template {
        data = <<EOF
[SERVICE]
    Flush         5
    Log_Level     info
    Daemon        off

[INPUT]
    Name              tail
    Path              /var/log/postgresql/*.log
    Tag               postgresql.*
    Refresh_Interval  5
    Mem_Buf_Limit     5MB

[OUTPUT]
    Name  stdout
    Match *
    Format json_lines
EOF
        destination = "local/fluent-bit-postgres.conf"
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }
}