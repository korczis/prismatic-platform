variable "datacenter" {
  description = "The datacenter where to deploy the application"
  type        = string
  default     = "dc1"
}

variable "region" {
  description = "The region where to deploy the application"
  type        = string
  default     = "global"
}

variable "namespace" {
  description = "The namespace where to deploy the application"
  type        = string
  default     = "default"
}

variable "image_tag" {
  description = "Docker image tag to deploy"
  type        = string
  default     = "latest"
}

variable "registry_url" {
  description = "Docker registry URL"
  type        = string
  default     = "docker.io"
}

variable "app_name" {
  description = "Application name"
  type        = string
  default     = "prismatic-platform"
}

job "prismatic-platform" {
  datacenters = [var.datacenter]
  region      = var.region
  namespace   = var.namespace
  type        = "service"

  # Job constraints
  constraint {
    attribute = "${attr.kernel.name}"
    value     = "linux"
  }

  # Update strategy
  update {
    max_parallel      = 1
    min_healthy_time  = "10s"
    healthy_deadline  = "3m"
    progress_deadline = "10m"
    auto_revert       = false
    canary            = 0
  }

  # Migrate strategy
  migrate {
    max_parallel     = 1
    health_check     = "checks"
    min_healthy_time = "10s"
    healthy_deadline = "5m"
  }

  # PostgreSQL Database Service
  group "database" {
    count = 1

    # Restart policy
    restart {
      attempts = 2
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    # Ephemeral disk for database files
    ephemeral_disk {
      size = 3000
      migrate = true
      sticky  = true
    }

    # Network configuration
    network {
      port "postgres" {
        static = 5432
      }
    }

    # PostgreSQL task
    task "postgres" {
      driver = "docker"

      config {
        image = "postgres:15-alpine"
        ports = ["postgres"]

        volumes = [
          "local/init.sql:/docker-entrypoint-initdb.d/init.sql"
        ]
      }

      # Environment variables
      env {
        POSTGRES_DB       = "prismatic_prod"
        POSTGRES_USER     = "prismatic"
        POSTGRES_PASSWORD = ***REMOVED***
        PGDATA           = "/var/lib/postgresql/data/pgdata"
      }

      # Database initialization script
      template {
        data = <<EOF
-- Initialize database
CREATE DATABASE IF NOT EXISTS prismatic_prod;
GRANT ALL PRIVILEGES ON DATABASE prismatic_prod TO prismatic;
EOF
        destination = "local/init.sql"
      }

      # Resource requirements
      resources {
        cpu    = 500
        memory = 512
      }

      # Health check
      service {
        name = "postgres"
        port = "postgres"

        check {
          type     = "tcp"
          interval = "10s"
          timeout  = "2s"
        }
      }
    }
  }

  # Redis Cache Service (for ETS adapter alternative)
  group "cache" {
    count = 1

    restart {
      attempts = 2
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    network {
      port "redis" {
        static = 6379
      }
    }

    task "redis" {
      driver = "docker"

      config {
        image = "redis:7-alpine"
        ports = ["redis"]
        args  = ["redis-server", "--appendonly", "yes"]
      }

      resources {
        cpu    = 256
        memory = 256
      }

      service {
        name = "redis"
        port = "redis"

        check {
          type     = "tcp"
          interval = "10s"
          timeout  = "2s"
        }
      }
    }
  }

  # Prismatic Web Application
  group "web" {
    count = 2

    restart {
      attempts = 2
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    # Rolling deployment
    update {
      max_parallel      = 1
      min_healthy_time  = "10s"
      healthy_deadline  = "3m"
      progress_deadline = "10m"
      auto_revert       = true
      canary            = 1
    }

    network {
      port "http" {
        to = 4000
      }
      port "epmd" {
        to = 4369
      }
      port "beam" {
        to = 9001
      }
    }

    # Load balancer service
    service {
      name = "prismatic-web"
      port = "http"
      tags = [
        "traefik.enable=true",
        "traefik.http.routers.prismatic.rule=Host(`prismatic.local`)",
        "traefik.http.routers.prismatic.tls=true",
        "traefik.http.services.prismatic.loadbalancer.server.port=4000",
        "traefik.http.services.prismatic.loadbalancer.healthcheck.path=/health",
        "traefik.http.services.prismatic.loadbalancer.healthcheck.interval=30s"
      ]

      check {
        type     = "http"
        path     = "/health"
        interval = "10s"
        timeout  = "2s"
      }

      check {
        type     = "tcp"
        interval = "10s"
        timeout  = "2s"
      }
    }

    # Prismatic application task
    task "prismatic-app" {
      driver = "docker"

      config {
        image = "${var.registry_url}/${var.app_name}:${var.image_tag}"
        ports = ["http", "epmd", "beam"]

        # Enable init to handle signals properly
        init = true
      }

      # Environment configuration
      env {
        # Phoenix/Elixir configuration
        PORT                = "${NOMAD_PORT_http}"
        NODE_NAME          = "prismatic@${NOMAD_IP_http}"
        COOKIE             = "prismatic-cookie"
        MIX_ENV            = "prod"

        # Database configuration
        DATABASE_URL       = "ecto://prismatic:prismatic_password@${NOMAD_ADDR_database_postgres}/prismatic_prod"
        POOL_SIZE         = "10"

        # Cache configuration
        REDIS_URL         = "redis://${NOMAD_ADDR_cache_redis}/0"

        # Security
        SECRET_KEY_BASE   = "supersecretkeythatshouldbegeneratedproperly"

        # Monitoring
        ERROR_TRACKER_ENABLED = "true"

        # Phoenix LiveView
        LIVE_VIEW_SALT    = "livevievwsalt"

        # Application-specific
        ECTO_IPV6         = "false"
        DNS_CLUSTER_QUERY = ""
      }

      # Configuration template for runtime.exs overrides
      template {
        data = <<EOF
# Nomad-specific runtime configuration
import Config

# Database configuration with service discovery
config :prismatic, Prismatic.Repo,
  url: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
  socket_options: []

# Phoenix endpoint configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [ip: {0, 0, 0, 0, 0, 0, 0, 0}, port: String.to_integer(System.get_env("PORT") || "4000")],
  secret_key_base: System.get_env("SECRET_KEY_BASE"),
  server: true,
  check_origin: false

# Cache configuration
config :prismatic, :cache,
  adapter: :redis,
  url: System.get_env("REDIS_URL")

# Cluster configuration for distributed Elixir
config :libcluster,
  topologies: [
    nomad: [
      strategy: Cluster.Strategy.Gossip,
      config: [
        port: 45892,
        if_addr: "0.0.0.0",
        multicast_addr: "230.1.1.251",
        multicast_ttl: 1,
        secret: "prismatic-cluster-secret"
      ]
    ]
  ]
EOF
        destination = "local/runtime_nomad.exs"
      }

      # Application startup script
      template {
        data = <<EOF
#!/bin/bash
set -e

echo "Starting Prismatic Platform..."

# Wait for database to be ready
echo "Waiting for database..."
while ! nc -z {{ env "NOMAD_ADDR_database_postgres" | split ":" | index 0 }} {{ env "NOMAD_ADDR_database_postgres" | split ":" | index 1 }}; do
  sleep 1
done
echo "Database is ready!"

# Wait for cache to be ready
echo "Waiting for cache..."
while ! nc -z {{ env "NOMAD_ADDR_cache_redis" | split ":" | index 0 }} {{ env "NOMAD_ADDR_cache_redis" | split ":" | index 1 }}; do
  sleep 1
done
echo "Cache is ready!"

# Run database migrations
echo "Running database migrations..."
/opt/app/bin/prismatic eval "Prismatic.Release.migrate"

# Start the application
echo "Starting application..."
exec /opt/app/bin/prismatic start
EOF
        destination = "local/start.sh"
        perms       = "755"
      }

      # Health check script
      template {
        data = <<EOF
#!/bin/bash
# Health check script
curl -f http://localhost:${NOMAD_PORT_http}/health || exit 1
EOF
        destination = "local/health_check.sh"
        perms       = "755"
      }

      # Resource requirements
      resources {
        cpu    = 1000
        memory = 1024
      }

      # Lifecycle hooks
      lifecycle {
        hook    = "prestart"
        sidecar = false
      }
    }

    # Sidecar task for log shipping (optional)
    task "log-shipper" {
      driver = "docker"
      lifecycle {
        hook    = "poststart"
        sidecar = true
      }

      config {
        image = "fluent/fluent-bit:2.0"
        volumes = [
          "local/fluent-bit.conf:/fluent-bit/etc/fluent-bit.conf"
        ]
      }

      template {
        data = <<EOF
[SERVICE]
    Flush         1
    Log_Level     info
    Daemon        off
    Parsers_File  parsers.conf

[INPUT]
    Name              tail
    Path              /alloc/logs/*.log
    Tag               prismatic.*
    Refresh_Interval  5
    Mem_Buf_Limit     5MB

[OUTPUT]
    Name  stdout
    Match *
EOF
        destination = "local/fluent-bit.conf"
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }

  # Background job processor (if needed)
  group "workers" {
    count = 1

    restart {
      attempts = 2
      interval = "30m"
      delay    = "15s"
      mode     = "fail"
    }

    task "worker" {
      driver = "docker"

      config {
        image = "${var.registry_url}/${var.app_name}:${var.image_tag}"
        command = "/opt/app/bin/prismatic"
        args = ["eval", "Prismatic.Worker.start_link()"]
      }

      env {
        MIX_ENV            = "prod"
        DATABASE_URL       = "ecto://prismatic:prismatic_password@${NOMAD_ADDR_database_postgres}/prismatic_prod"
        REDIS_URL         = "redis://${NOMAD_ADDR_cache_redis}/0"
        NODE_NAME         = "worker@${NOMAD_IP_http}"
        COOKIE            = "prismatic-cookie"
      }

      resources {
        cpu    = 500
        memory = 512
      }

      service {
        name = "prismatic-worker"

        check {
          type     = "script"
          command  = "/bin/sh"
          args     = ["-c", "pgrep -f 'prismatic.*worker' || exit 1"]
          interval = "30s"
          timeout  = "5s"
        }
      }
    }
  }
}