variable "datacenter" {
  description = "The datacenter where to deploy Meilisearch"
  type        = string
  default     = "dc1"
}

variable "region" {
  description = "The region where to deploy Meilisearch"
  type        = string
  default     = "global"
}

variable "namespace" {
  description = "The namespace where to deploy Meilisearch"
  type        = string
  default     = "default"
}

variable "meilisearch_version" {
  description = "Meilisearch version to deploy"
  type        = string
  default     = "v1.5"
}

variable "master_key" {
  description = "Meilisearch master key for API authentication"
  type        = string
  default     = "prismatic-master-key-change-in-production"
  sensitive   = true
}

variable "environment" {
  description = "Meilisearch environment (development/production)"
  type        = string
  default     = "development"
}

variable "data_path" {
  description = "Host path for persistent data storage"
  type        = string
  default     = "/opt/nomad/data/meilisearch"
}

job "meilisearch" {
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
    healthy_deadline  = "3m"
    progress_deadline = "10m"
    auto_revert       = true
    canary            = 0
  }

  migrate {
    max_parallel     = 1
    health_check     = "checks"
    min_healthy_time = "10s"
    healthy_deadline = "3m"
  }

  group "meilisearch" {
    count = 1

    restart {
      attempts = 3
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    # Persistent storage for search indices
    volume "meilisearch-data" {
      type            = "host"
      source          = "meilisearch-data"
      read_only       = false
      attachment_mode = "file-system"
      access_mode     = "single-node-writer"
    }

    network {
      port "http" {
        static = 7700
        to     = 7700
      }
    }

    service {
      name = "meilisearch"
      port = "http"
      tags = [
        "search",
        "meilisearch",
        "prismatic",
        "version-${var.meilisearch_version}",
        "environment-${var.environment}"
      ]

      check {
        type     = "tcp"
        interval = "10s"
        timeout  = "3s"
      }

      check {
        type     = "http"
        name     = "meilisearch-health"
        path     = "/health"
        interval = "30s"
        timeout  = "5s"
        header {
          Authorization = ["Bearer ${var.master_key}"]
        }
      }

      check {
        type     = "http"
        name     = "meilisearch-stats"
        path     = "/stats"
        interval = "60s"
        timeout  = "10s"
        header {
          Authorization = ["Bearer ${var.master_key}"]
        }
      }

      meta {
        version     = var.meilisearch_version
        environment = var.environment
        purpose     = "prismatic-search"
      }
    }

    task "meilisearch" {
      driver = "docker"

      volume_mount {
        volume      = "meilisearch-data"
        destination = "/meili_data"
        read_only   = false
      }

      config {
        image = "getmeili/meilisearch:${var.meilisearch_version}"
        ports = ["http"]

        # Enable connection from host network
        network_mode = "host"

        volumes = [
          "local/meilisearch.toml:/meili_data/config.toml"
        ]
      }

      # Environment variables
      env {
        MEILI_ENV                = var.environment
        MEILI_MASTER_KEY        = var.master_key
        MEILI_DB_PATH           = "/meili_data"
        MEILI_HTTP_ADDR         = "0.0.0.0:7700"
        MEILI_NO_ANALYTICS      = "true"
        MEILI_LOG_LEVEL         = "INFO"
        MEILI_MAX_INDEXING_MEMORY = "512MiB"
        MEILI_MAX_INDEXING_THREADS = "4"
        MEILI_SNAPSHOT_DIR      = "/meili_data/snapshots"
        MEILI_DUMP_DIR          = "/meili_data/dumps"
      }

      # Meilisearch configuration file
      template {
        data = <<EOF
# Meilisearch configuration for Prismatic Platform
# https://docs.meilisearch.com/learn/configuration/instance_options.html

# Server configuration
env = "${var.environment}"
master_key = "${var.master_key}"
db_path = "/meili_data"
http_addr = "0.0.0.0:7700"

# Performance settings
max_indexing_memory = "512MiB"
max_indexing_threads = 4

# Security settings
no_analytics = true

# Logging
log_level = "INFO"

# Snapshots and dumps
snapshot_dir = "/meili_data/snapshots"
dump_dir = "/meili_data/dumps"
schedule_snapshot = true

# Import snapshot on restart if available
import_snapshot = "/meili_data/snapshots/latest.snapshot"

# Experimental features (enable as needed)
# experimental_enable_metrics = false
# experimental_reduce_indexing_memory_usage = false
EOF
        destination = "local/meilisearch.toml"
        change_mode = "restart"
      }

      # Index management script
      template {
        data = <<EOF
#!/bin/bash
# Meilisearch index management script for Prismatic Platform

set -e

MEILISEARCH_URL="http://localhost:7700"
MASTER_KEY="${var.master_key}"

# Function to create an index
create_index() {
    local index_name=$1
    local primary_key=$2

    echo "Creating index: $index_name"

    curl -X POST "$MEILISEARCH_URL/indexes" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d "{
             \"uid\": \"$index_name\",
             \"primaryKey\": \"$primary_key\"
         }"
}

# Function to configure index settings
configure_index() {
    local index_name=$1

    echo "Configuring index: $index_name"

    # Set searchable attributes
    curl -X PUT "$MEILISEARCH_URL/indexes/$index_name/settings/searchable-attributes" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d '["title", "content", "description", "tags"]'

    # Set filterable attributes
    curl -X PUT "$MEILISEARCH_URL/indexes/$index_name/settings/filterable-attributes" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d '["status", "category", "created_at", "updated_at"]'

    # Set sortable attributes
    curl -X PUT "$MEILISEARCH_URL/indexes/$index_name/settings/sortable-attributes" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d '["created_at", "updated_at", "title"]'

    # Set ranking rules
    curl -X PUT "$MEILISEARCH_URL/indexes/$index_name/settings/ranking-rules" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d '[
             "words",
             "typo",
             "proximity",
             "attribute",
             "sort",
             "exactness"
         ]'

    # Set stop words
    curl -X PUT "$MEILISEARCH_URL/indexes/$index_name/settings/stop-words" \
         -H "Content-Type: application/json" \
         -H "Authorization: Bearer $MASTER_KEY" \
         -d '["the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for", "of", "with", "by"]'
}

# Wait for Meilisearch to be ready
echo "Waiting for Meilisearch to be ready..."
while ! curl -f "$MEILISEARCH_URL/health" -H "Authorization: Bearer $MASTER_KEY" >/dev/null 2>&1; do
    sleep 1
done
echo "Meilisearch is ready!"

# Create default indexes for Prismatic Platform
create_index "prismatic_storage" "id"
create_index "prismatic_documents" "id"
create_index "prismatic_users" "id"
create_index "prismatic_adapters" "id"

# Configure indexes
configure_index "prismatic_storage"
configure_index "prismatic_documents"
configure_index "prismatic_users"
configure_index "prismatic_adapters"

echo "Index setup completed successfully!"
EOF
        destination = "local/setup_indexes.sh"
        perms       = "755"
      }

      # Backup script
      template {
        data = <<EOF
#!/bin/bash
# Meilisearch backup script for Prismatic Platform

set -e

MEILISEARCH_URL="http://localhost:7700"
MASTER_KEY="${var.master_key}"
BACKUP_DIR="/meili_data/backups"
DATE=$(date +%Y%m%d_%H%M%S)

# Create backup directory if it doesn't exist
mkdir -p "$BACKUP_DIR"

echo "Creating Meilisearch backup: $DATE"

# Create a dump of all data
curl -X POST "$MEILISEARCH_URL/dumps" \
     -H "Authorization: Bearer $MASTER_KEY"

# Wait for dump to complete
echo "Waiting for dump to complete..."
sleep 10

# Move the dump to our backup directory
DUMP_FILE=$(ls -t /meili_data/dumps/*.dump | head -1)
if [ -f "$DUMP_FILE" ]; then
    cp "$DUMP_FILE" "$BACKUP_DIR/meilisearch_backup_$DATE.dump"
    echo "Backup created: $BACKUP_DIR/meilisearch_backup_$DATE.dump"
else
    echo "Error: Dump file not found"
    exit 1
fi

# Clean up old backups (keep last 7 days)
find "$BACKUP_DIR" -name "*.dump" -mtime +7 -delete

echo "Backup completed successfully!"
EOF
        destination = "local/backup.sh"
        perms       = "755"
      }

      # Health check script
      template {
        data = <<EOF
#!/bin/bash
# Meilisearch health check script

MEILISEARCH_URL="http://localhost:7700"
MASTER_KEY="${var.master_key}"

# Check if Meilisearch is responding
HEALTH_RESPONSE=$(curl -s -w "%{http_code}" "$MEILISEARCH_URL/health" \
                       -H "Authorization: Bearer $MASTER_KEY" \
                       -o /dev/null)

if [ "$HEALTH_RESPONSE" = "200" ]; then
    echo "Meilisearch is healthy"
    exit 0
else
    echo "Meilisearch health check failed (HTTP $HEALTH_RESPONSE)"
    exit 1
fi
EOF
        destination = "local/health_check.sh"
        perms       = "755"
      }

      # Monitoring script
      template {
        data = <<EOF
#!/bin/bash
# Meilisearch monitoring script

MEILISEARCH_URL="http://localhost:7700"
MASTER_KEY="${var.master_key}"

echo "=== Meilisearch Status ==="
echo "URL: $MEILISEARCH_URL"
echo "Time: $(date)"
echo

# Get version info
echo "=== Version Info ==="
curl -s "$MEILISEARCH_URL/version" \
     -H "Authorization: Bearer $MASTER_KEY" | jq '.'
echo

# Get stats
echo "=== Statistics ==="
curl -s "$MEILISEARCH_URL/stats" \
     -H "Authorization: Bearer $MASTER_KEY" | jq '.'
echo

# List indexes
echo "=== Indexes ==="
curl -s "$MEILISEARCH_URL/indexes" \
     -H "Authorization: Bearer $MASTER_KEY" | jq '.results[] | {uid: .uid, primaryKey: .primaryKey, createdAt: .createdAt, updatedAt: .updatedAt}'
echo

# Get tasks status
echo "=== Recent Tasks ==="
curl -s "$MEILISEARCH_URL/tasks?limit=10" \
     -H "Authorization: Bearer $MASTER_KEY" | jq '.results[] | {uid: .uid, status: .status, type: .type, enqueuedAt: .enqueuedAt}'
EOF
        destination = "local/monitor.sh"
        perms       = "755"
      }

      resources {
        cpu    = 500   # 0.5 CPU cores
        memory = 768   # 768MB RAM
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

    # Optional: Index setup sidecar task
    task "index-setup" {
      driver = "docker"
      lifecycle {
        hook    = "poststart"
        sidecar = false
      }

      config {
        image = "curlimages/curl:latest"
        command = "/bin/sh"
        args = ["/local/setup_indexes.sh"]
        volumes = [
          "local/setup_indexes.sh:/local/setup_indexes.sh"
        ]
      }

      template {
        data = file("local/setup_indexes.sh")
        destination = "local/setup_indexes.sh"
        perms       = "755"
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }

    # Optional: Log shipping sidecar
    task "meilisearch-logs" {
      driver = "docker"
      lifecycle {
        hook    = "poststart"
        sidecar = true
      }

      config {
        image = "fluent/fluent-bit:2.0"
        volumes = [
          "local/fluent-bit-meilisearch.conf:/fluent-bit/etc/fluent-bit.conf"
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
    Path              /meili_data/logs/*.log
    Tag               meilisearch.*
    Refresh_Interval  5
    Mem_Buf_Limit     5MB

[OUTPUT]
    Name  stdout
    Match *
    Format json_lines
EOF
        destination = "local/fluent-bit-meilisearch.conf"
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }
}