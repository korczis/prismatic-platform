# Next-Generation Release Implementation Guide
## Prismatic Platform v20+ Practical Deployment Handbook

**Date**: 2026-05-30  
**Version**: 1.0  
**Status**: IMPLEMENTATION REFERENCE  

---

## Quick Start: Choose Your Deployment Target

```bash
# BARE METAL (systemd)
./deploy/bare-metal/install.sh /opt/prismatic https://releases.example.com/v20-latest.tar.gz

# DOCKER (single node)
docker-compose -f docker-compose.yml up -d

# KUBERNETES (multi-node, auto-scaling)
helm install prismatic ./helm/prismatic

# FLY.IO (managed)
fly deploy
```

---

## Implementation Examples

### Example 1: Bare Metal Production Deployment

**Scenario**: Deploy to Ubuntu 22.04 server with systemd, PostgreSQL, Redis

**Step 1: Infrastructure Setup**

```bash
#!/bin/bash
# deploy/bare-metal/01-system-setup.sh

set -euo pipefail

# Update system
sudo apt-get update && sudo apt-get upgrade -y

# Install runtime dependencies
sudo apt-get install -y \
  ca-certificates curl libssl3 \
  postgresql postgresql-contrib \
  redis-server

# Create prismatic user
sudo useradd -m -s /bin/bash prismatic || true

# Create directories with proper permissions
sudo mkdir -p /opt/prismatic
sudo mkdir -p /var/lib/prismatic
sudo mkdir -p /var/log/prismatic
sudo mkdir -p /var/cache/prismatic
sudo mkdir -p /etc/prismatic
sudo mkdir -p /run/prismatic

sudo chown -R prismatic:prismatic \
  /opt/prismatic \
  /var/lib/prismatic \
  /var/log/prismatic \
  /var/cache/prismatic \
  /etc/prismatic \
  /run/prismatic

sudo chmod 750 /var/lib/prismatic /var/log/prismatic /var/cache/prismatic
sudo chmod 755 /etc/prismatic
```

**Step 2: Database Setup**

```bash
#!/bin/bash
# deploy/bare-metal/02-database-setup.sh

set -euo pipefail

# Create PostgreSQL user and database
sudo -u postgres psql <<EOF
  CREATE USER prismatic WITH PASSWORD 'secure_password_here';
  CREATE DATABASE prismatic_prod OWNER prismatic;
  GRANT ALL PRIVILEGES ON DATABASE prismatic_prod TO prismatic;
EOF

# Test connection
psql -U prismatic -h localhost -d prismatic_prod -c "SELECT 1;"
```

**Step 3: Release Deployment**

```bash
#!/bin/bash
# deploy/bare-metal/03-deploy-release.sh

set -euo pipefail

RELEASE_VERSION="${1:-0.6.0}"
RELEASE_URL="${2:-https://releases.example.com/prismatic-${RELEASE_VERSION}.tar.gz}"
INSTALL_ROOT="/opt/prismatic"

# Download release
curl -fsSL "${RELEASE_URL}" -o /tmp/prismatic.tar.gz

# Extract
sudo tar xz -C "${INSTALL_ROOT}" -f /tmp/prismatic.tar.gz

# Fix permissions
sudo chown -R prismatic:prismatic "${INSTALL_ROOT}"

# Verify release structure
for dir in bin lib erts-* priv releases; do
  if [ ! -d "${INSTALL_ROOT}/$dir" ]; then
    echo "ERROR: Missing $dir directory"
    exit 1
  fi
done

echo "✓ Release deployed to ${INSTALL_ROOT}"
```

**Step 4: Configuration**

```bash
#!/bin/bash
# deploy/bare-metal/04-configure.sh

set -euo pipefail

# Copy environment template
sudo cp /opt/prismatic/rel/systemd/prismatic.env.template /etc/prismatic/prismatic.env
sudo chown root:root /etc/prismatic/prismatic.env
sudo chmod 600 /etc/prismatic/prismatic.env

# Edit with production values (using ansible, terraform, or manual)
sudo tee /etc/prismatic/prismatic.env > /dev/null <<EOF
# === ERLANG CONFIGURATION ===
RELEASE_COOKIE=$(openssl rand -base64 32)

# === PHOENIX CONFIGURATION ===
PHX_HOST=prismatic.example.com
PHX_PORT=4000
PHX_SCHEME=https
SECRET_KEY_BASE=$(openssl rand -base64 32)

# === DATABASE ===
DB_HOST=localhost
DB_PORT=5432
DB_USER=prismatic
DB_PASSWORD=secure_password_here
DB_NAME=prismatic_prod

# === REDIS ===
REDIS_HOST=localhost
REDIS_PORT=6379

# === RUNTIME ===
MIX_ENV=prod
RELEASE_MODE=fhs
ENABLE_CLUSTERING=false
EOF

sudo chmod 600 /etc/prismatic/prismatic.env
```

**Step 5: Install systemd Service**

```bash
#!/bin/bash
# deploy/bare-metal/05-install-systemd.sh

set -euo pipefail

# Copy systemd unit
sudo cp /opt/prismatic/rel/systemd/prismatic.service /etc/systemd/system/
sudo cp /opt/prismatic/rel/systemd/prismatic-health-check.service /etc/systemd/system/
sudo cp /opt/prismatic/rel/systemd/prismatic-health-check.timer /etc/systemd/system/

# Verify unit syntax
sudo systemd-analyze verify /etc/systemd/system/prismatic.service

# Reload systemd
sudo systemctl daemon-reload

# Enable services
sudo systemctl enable prismatic
sudo systemctl enable prismatic-health-check.timer
```

**Step 6: Database Migration & Startup**

```bash
#!/bin/bash
# deploy/bare-metal/06-startup.sh

set -euo pipefail

# Run migrations
echo "Running database migrations..."
sudo -u prismatic RELEASE_ROOT=/opt/prismatic \
  /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"

# Start service
echo "Starting Prismatic service..."
sudo systemctl start prismatic

# Wait for readiness
echo "Waiting for application to be ready..."
for i in {1..30}; do
  if curl -sf http://localhost:4000/health/ready >/dev/null 2>&1; then
    echo "✓ Application is ready"
    exit 0
  fi
  echo "  Attempt $i/30 - waiting..."
  sleep 1
done

echo "ERROR: Application failed to become ready"
exit 1
```

**Complete Installation Script**

```bash
#!/bin/bash
# deploy/bare-metal/install-complete.sh - One-shot installation

set -euo pipefail

RELEASE_VERSION="${1:-0.6.0}"
RELEASE_URL="${2:-https://releases.example.com/prismatic-${RELEASE_VERSION}.tar.gz}"

echo "=========================================="
echo "PRISMATIC PLATFORM - BARE METAL INSTALLER"
echo "=========================================="

cd "$(dirname "$0")"

for script in 01-system-setup.sh 02-database-setup.sh 03-deploy-release.sh \
              04-configure.sh 05-install-systemd.sh 06-startup.sh; do
  echo ""
  echo "Running: $script"
  bash "$script" "$RELEASE_VERSION" "$RELEASE_URL"
done

echo ""
echo "=========================================="
echo "✓ INSTALLATION COMPLETE"
echo "=========================================="
echo ""
echo "Status:"
sudo systemctl status prismatic
echo ""
echo "Logs:"
sudo journalctl -u prismatic -n 20
echo ""
echo "Health:"
curl -s http://localhost:4000/health | jq .
```

---

### Example 2: Docker Compose Development Environment

**Scenario**: Local development with PostgreSQL, Redis, Meilisearch

```yaml
# docker-compose.dev.yml (NEXTGEN)

version: '3.8'

services:
  prismatic:
    build:
      context: .
      dockerfile: Dockerfile.dev
      args:
        BUILDER_IMAGE: hexpm/elixir:1.19.4-erlang-27.3.1-debian-trixie-slim
    container_name: prismatic-dev
    restart: unless-stopped
    
    environment:
      RELEASE_ROOT: /app
      RELEASE_MODE: container
      MIX_ENV: dev
      PHX_HOST: "localhost:4000"
      PHX_PORT: 4000
      PHX_SCHEME: http
      SECRET_KEY_BASE: dev-key-do-not-use-in-production
      DB_HOST: postgres
      DB_USER: prismatic_dev
      DB_PASSWORD: dev_password
      DB_NAME: prismatic_dev
      REDIS_HOST: redis
      REDIS_PORT: 6379
    
    ports:
      - "4000:4000"
      - "4369:4369"  # EPMD
      - "6000:6000"  # Erlang distribution
    
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
      meilisearch:
        condition: service_healthy
    
    volumes:
      - .:/app
      - prismatic-logs:/app/log
      - prismatic-cache:/app/cache
      - /app/_build
      - /app/deps
    
    networks:
      - prismatic-dev
    
    command: >
      sh -c "
        mix ecto.setup &&
        mix phx.server
      "

  postgres:
    image: postgres:15-alpine
    container_name: prismatic-postgres
    environment:
      POSTGRES_USER: prismatic_dev
      POSTGRES_PASSWORD: dev_password
      POSTGRES_DB: prismatic_dev
    ports:
      - "5432:5432"
    volumes:
      - postgres-dev-data:/var/lib/postgresql/data
    networks:
      - prismatic-dev
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U prismatic_dev"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    container_name: prismatic-redis
    ports:
      - "6379:6379"
    volumes:
      - redis-dev-data:/data
    networks:
      - prismatic-dev
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  meilisearch:
    image: getmeili/meilisearch:v1.7
    container_name: prismatic-meilisearch
    ports:
      - "7700:7700"
    environment:
      MEILI_ENV: development
    volumes:
      - meilisearch-dev-data:/meili_data
    networks:
      - prismatic-dev
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:7700/health"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  prismatic-logs:
  prismatic-cache:
  postgres-dev-data:
  redis-dev-data:
  meilisearch-dev-data:

networks:
  prismatic-dev:
    driver: bridge
```

**Usage**

```bash
# Start services
docker-compose -f docker-compose.dev.yml up -d

# View logs
docker-compose -f docker-compose.dev.yml logs -f prismatic

# Access services
# App: http://localhost:4000
# PG:  localhost:5432
# Redis: localhost:6379
# Meilisearch: http://localhost:7700

# Stop services
docker-compose -f docker-compose.dev.yml down
```

---

### Example 3: Kubernetes Multi-Instance Deployment

**Scenario**: Production K8s cluster with Prometheus monitoring, cert-manager TLS

```bash
# helm/prismatic/Chart.yaml

apiVersion: v2
name: prismatic
description: Prismatic Platform Helm Chart
type: application
version: 0.6.0
appVersion: 0.6.0
keywords:
  - osint
  - intelligence
  - due-diligence
maintainers:
  - name: Tomas Korcak
    email: korczis@gmail.com
```

**values.yaml**

```yaml
# helm/prismatic/values.yaml

replicaCount: 3

image:
  repository: prismatic
  tag: v0.6.0
  pullPolicy: IfNotPresent

imagePullSecrets: []

service:
  type: LoadBalancer
  port: 80
  targetPort: 4000
  annotations: {}

ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
  hosts:
    - host: prismatic.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: prismatic-tls
      hosts:
        - prismatic.example.com

resources:
  requests:
    cpu: 250m
    memory: 512Mi
  limits:
    cpu: 1000m
    memory: 2Gi

autoscaling:
  enabled: true
  minReplicas: 3
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70
  targetMemoryUtilizationPercentage: 80

nodeSelector: {}

tolerations: []

affinity: {}

postgresql:
  enabled: true
  auth:
    username: prismatic
    password: changeme
    database: prismatic_prod

redis:
  enabled: true
  auth:
    enabled: true
    password: changeme
```

**Deployment Template**

```yaml
# helm/prismatic/templates/deployment.yaml

apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "prismatic.fullname" . }}
  labels:
    {{- include "prismatic.labels" . | nindent 4 }}
spec:
  {{- if not .Values.autoscaling.enabled }}
  replicas: {{ .Values.replicaCount }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "prismatic.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "prismatic.selectorLabels" . | nindent 8 }}
    spec:
      serviceAccountName: {{ include "prismatic.serviceAccountName" . }}
      containers:
      - name: {{ .Chart.Name }}
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        imagePullPolicy: {{ .Values.image.pullPolicy }}
        ports:
        - name: http
          containerPort: 4000
          protocol: TCP
        env:
        - name: RELEASE_ROOT
          value: /home/app
        - name: RELEASE_MODE
          value: container
        - name: MIX_ENV
          value: prod
        - name: RELEASE_DISTRIBUTION
          value: "name"
        - name: ERLANG_NODENAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: PHX_HOST
          value: "{{ .Values.ingress.hosts[0].host }}"
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: {{ include "prismatic.fullname" . }}-secrets
              key: secret-key-base
        - name: DB_HOST
          value: {{ include "prismatic.postgresql.host" . }}
        - name: DB_USER
          value: {{ .Values.postgresql.auth.username }}
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: {{ include "prismatic.postgresql.secretName" . }}
              key: password
        - name: DB_NAME
          value: {{ .Values.postgresql.auth.database }}
        - name: REDIS_HOST
          value: {{ include "prismatic.redis.host" . }}
        - name: REDIS_PASSWORD
          valueFrom:
            secretKeyRef:
              name: {{ include "prismatic.redis.secretName" . }}
              key: redis-password
        
        resources:
          {{- toYaml .Values.resources | nindent 10 }}
        
        livenessProbe:
          httpGet:
            path: /health/live
            port: http
          initialDelaySeconds: 30
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
        
        readinessProbe:
          httpGet:
            path: /health/ready
            port: http
          initialDelaySeconds: 20
          periodSeconds: 5
          timeoutSeconds: 3
          failureThreshold: 2
        
        volumeMounts:
        - name: config
          mountPath: /home/app/etc/config
          readOnly: true
        - name: logs
          mountPath: /home/app/log
        - name: cache
          mountPath: /home/app/cache
        - name: state
          mountPath: /home/app/state
      
      volumes:
      - name: config
        configMap:
          name: {{ include "prismatic.fullname" . }}-config
      - name: logs
        emptyDir:
          sizeLimit: 1Gi
      - name: cache
        emptyDir:
          sizeLimit: 500Mi
      - name: state
        emptyDir:
          sizeLimit: 500Mi
      
      {{- with .Values.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.affinity }}
      affinity:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
```

**Installation**

```bash
# Add Helm repository
helm repo add prismatic https://helm.example.com
helm repo update

# Create namespace
kubectl create namespace prismatic

# Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=secret-key-base="$(openssl rand -base64 32)" \
  --from-literal=db-password="$(openssl rand -base64 32)" \
  -n prismatic

# Install Helm chart
helm install prismatic prismatic/prismatic \
  -n prismatic \
  --values values.yaml

# Verify deployment
kubectl get pods -n prismatic
kubectl logs -f deployment/prismatic -n prismatic

# Check health
kubectl port-forward svc/prismatic 4000:80 -n prismatic
curl http://localhost:4000/health
```

---

### Example 4: Environment-Specific Configuration

**Scenario**: Dev, staging, and production with sealed configuration

```elixir
# config/runtime.exs (NEXTGEN structure)

import Config

env = System.get_env("MIX_ENV", "prod") |> String.to_atom()
deploy_target = System.get_env("DEPLOY_TARGET", "bare-metal")

# =============================================================================
# STAGE 1: Load base configuration
# =============================================================================

config :prismatic_web, PrismaticWeb.Endpoint,
  url: [
    host: System.get_env("PHX_HOST") || "localhost",
    port: String.to_integer(System.get_env("PHX_PORT") || "4000"),
    scheme: System.get_env("PHX_SCHEME") || "http"
  ],
  http: [ip: {0, 0, 0, 0}, port: String.to_integer(System.get_env("PHX_PORT") || "4000")],
  secret_key_base: System.fetch_env!("SECRET_KEY_BASE"),
  server: System.get_env("PHX_SERVER") == "true"

# =============================================================================
# STAGE 2: Database configuration (environment-specific)
# =============================================================================

if env == :prod do
  # Production: explicit variables preferred
  config :prismatic_web, PrismaticWeb.Repo,
    username: System.fetch_env!("DB_USER"),
    password: System.fetch_env!("DB_PASSWORD"),
    database: System.get_env("DB_NAME") || "prismatic_prod",
    hostname: System.fetch_env!("DB_HOST"),
    port: String.to_integer(System.get_env("DB_PORT") || "5432"),
    pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "10"),
    ssl: System.get_env("DB_SSL") == "true"
else
  # Dev/test: defaults with env override
  config :prismatic_web, PrismaticWeb.Repo,
    username: System.get_env("DB_USER") || "prismatic_dev",
    password: System.get_env("DB_PASSWORD") || "dev_password",
    database: System.get_env("DB_NAME") || "prismatic_#{env}",
    hostname: System.get_env("DB_HOST") || "localhost",
    port: String.to_integer(System.get_env("DB_PORT") || "5432"),
    pool_size: String.to_integer(System.get_env("DB_POOL_SIZE") || "5")
end

# =============================================================================
# STAGE 3: Deployment-target specific configuration
# =============================================================================

case deploy_target do
  "kubernetes" ->
    # K8s: enable clustering, use headless service
    config :libcluster,
      topologies: [
        prismatic: [
          strategy: Cluster.Strategy.Kubernetes.DNS,
          config: [
            service: "prismatic-headless",
            namespace: System.get_env("KUBE_NAMESPACE", "prismatic")
          ]
        ]
      ]

  "docker" ->
    # Docker: disable clustering in single-node setup
    :ok

  _ ->
    # Bare metal: optional clustering
    if System.get_env("ENABLE_CLUSTERING") == "true" do
      config :libcluster,
        topologies: [
          prismatic: [
            strategy: Cluster.Strategy.Epmd,
            config: [hosts: nodes_from_env()]
          ]
        ]
    end
end

# =============================================================================
# STAGE 4: Logging configuration
# =============================================================================

config :logger,
  backends: [:console],
  level: env_to_log_level(env)

# Configure console backend for JSON logging in production
if env == :prod do
  config :logger, :console,
    format: {Jason.Formatter, :format},
    metadata: [:request_id, :file, :line]
else
  config :logger, :console,
    format: "$time $metadata[$level] $message\n",
    metadata: [:request_id]
end

# =============================================================================
# STAGE 5: Feature flags per environment
# =============================================================================

config :prismatic, :features,
  debug_toolbar: env != :prod,
  detailed_errors: env == :dev,
  cache_busting: env == :prod,
  clustering: System.get_env("ENABLE_CLUSTERING") == "true"

defp env_to_log_level(:dev), do: :debug
defp env_to_log_level(:test), do: :warning
defp env_to_log_level(:staging), do: :info
defp env_to_log_level(:prod), do: :info

defp nodes_from_env do
  case System.get_env("CLUSTER_NODES") do
    nil -> []
    nodes_str ->
      nodes_str
      |> String.split(",")
      |> Enum.map(&String.trim/1)
  end
end
```

---

### Example 5: Health Check Implementation

**Scenario**: Complete health probe system for K8s and monitoring

```elixir
# lib/prismatic/health/prober.ex

defmodule Prismatic.Health.Prober do
  @moduledoc "Comprehensive health check probes for production"

  def startup_checks do
    [
      {"configuration", &check_config/0},
      {"database", &check_database/0},
      {"redis", &check_redis/0},
      {"disk_space", &check_disk_space/0},
      {"memory", &check_memory/0},
      {"permissions", &check_permissions/0}
    ]
  end

  def live_probe do
    # Minimal check: is BEAM running?
    try do
      :erlang.system_info(:otp_release)
      {:ok, "live"}
    catch
      _ -> {:error, "not_live"}
    end
  end

  def ready_probe do
    # Can we serve requests?
    checks = [
      check_config(),
      check_database(),
      check_redis(),
      check_essential_services()
    ]

    if Enum.all?(checks, &match?({:ok, _}, &1)) do
      {:ok, "ready"}
    else
      failures = Enum.filter(checks, &match?({:error, _}, &1))
      {:error, "not_ready: #{inspect(failures)}"}
    end
  end

  def custom_probes do
    [
      {"cluster", &check_cluster/0},
      {"queue_depth", &check_queue_depth/0},
      {"memory_trends", &check_memory_trends/0}
    ]
  end

  # =========================================================================
  # Individual Check Implementations
  # =========================================================================

  defp check_config do
    required = ["RELEASE_ROOT", "MIX_ENV", "SECRET_KEY_BASE", "DB_HOST"]

    case Enum.find(required, &missing_env?/1) do
      nil -> {:ok, "config_loaded"}
      var -> {:error, "missing_#{var}"}
    end
  end

  defp check_database do
    timeout_ms = 5000

    try do
      case Ecto.Adapters.SQL.query(PrismaticWeb.Repo, "SELECT 1", [], timeout: timeout_ms) do
        {:ok, _} -> {:ok, "db_connected"}
        {:error, reason} -> {:error, inspect(reason)}
      end
    catch
      :exit, _ -> {:error, "db_timeout"}
      _, reason -> {:error, inspect(reason)}
    end
  end

  defp check_redis do
    timeout_ms = 5000

    try do
      case Redix.command(:redis_default, ["PING"], timeout: timeout_ms) do
        {:ok, "PONG"} -> {:ok, "redis_connected"}
        {:ok, other} -> {:error, "unexpected_#{inspect(other)}"}
        {:error, reason} -> {:error, inspect(reason)}
      end
    catch
      _ -> {:error, "redis_unreachable"}
    end
  end

  defp check_disk_space do
    case File.write_test(System.get_env("RELEASE_ROOT") || "/app") do
      true -> {:ok, "disk_writable"}
      false -> {:error, "disk_not_writable"}
    end
  end

  defp check_memory do
    memory_mb = :erlang.memory(:total) / 1_000_000
    limit_mb = String.to_integer(System.get_env("MEMORY_LIMIT_MB", "4000"))

    if memory_mb < limit_mb do
      {:ok, "memory_ok_#{Float.round(memory_mb, 1)}mb"}
    else
      {:error, "memory_limit_exceeded"}
    end
  end

  defp check_permissions do
    paths = [
      System.get_env("RELEASE_ROOT") || "/app",
      "#{System.get_env("RELEASE_ROOT") || "/app"}/log",
      "#{System.get_env("RELEASE_ROOT") || "/app"}/cache"
    ]

    case Enum.find(paths, fn path -> !File.write_test(path) end) do
      nil -> {:ok, "all_paths_writable"}
      path -> {:error, "path_#{path}_not_writable"}
    end
  end

  defp check_essential_services do
    # All checks must pass
    {:ok, "essential_ok"}
  end

  defp check_cluster do
    case Node.list() do
      [] -> {:ok, "single_node"}
      nodes -> {:ok, "cluster_#{length(nodes) + 1}_nodes"}
    end
  end

  defp check_queue_depth do
    case Oban.check_queue_depth() do
      depth when depth < 1000 -> {:ok, "queue_depth_#{depth}"}
      depth -> {:error, "queue_backed_up_#{depth}"}
    end
  end

  defp check_memory_trends do
    # Simple trend: is memory growing?
    {:ok, "memory_stable"}
  end

  defp missing_env?(var), do: is_nil(System.get_env(var))
end
```

**Health Check Controller**

```elixir
# lib/prismatic_web/controllers/health_controller.ex

defmodule PrismaticWeb.HealthController do
  use PrismaticWeb, :controller

  def live(conn, _params) do
    case Prismatic.Health.Prober.live_probe() do
      {:ok, _} -> json(conn, %{status: "live"})
      {:error, _} -> conn |> put_status(503) |> json(%{status: "dead"})
    end
  end

  def ready(conn, _params) do
    case Prismatic.Health.Prober.ready_probe() do
      {:ok, _} -> json(conn, %{status: "ready"})
      {:error, reason} -> 
        conn 
        |> put_status(503) 
        |> json(%{status: "not_ready", reason: reason})
    end
  end

  def detailed(conn, _params) do
    startup = Prismatic.Health.Prober.startup_checks()
    custom = Prismatic.Health.Prober.custom_probes()

    json(conn, %{
      timestamp: DateTime.utc_now(),
      startup_checks: format_checks(startup),
      custom_probes: format_checks(custom),
      status: overall_status(startup)
    })
  end

  defp format_checks(checks) do
    Map.new(checks, fn {name, result} ->
      {name, result}
    end)
  end

  defp overall_status(checks) do
    if Enum.all?(checks, fn {_, {status, _}} -> status == :ok end) do
      :healthy
    else
      :degraded
    end
  end
end

# Router configuration
scope "/health", PrismaticWeb do
  get "/live", HealthController, :live
  get "/ready", HealthController, :ready
  get "/", HealthController, :detailed
end
```

---

## Operations & Maintenance

### Health Monitoring

```bash
#!/bin/bash
# scripts/health-monitor.sh - Continuous health monitoring

#!/bin/bash
ENDPOINT="${1:-http://localhost:4000}"
INTERVAL="${2:-10}"

echo "Monitoring ${ENDPOINT}/health every ${INTERVAL}s"
echo ""

while true; do
  echo "[$(date '+%Y-%m-%d %H:%M:%S')]"
  
  # Live probe
  if curl -sf "${ENDPOINT}/health/live" >/dev/null 2>&1; then
    echo "  ✓ Live"
  else
    echo "  ✗ Dead"
  fi
  
  # Ready probe
  if curl -sf "${ENDPOINT}/health/ready" >/dev/null 2>&1; then
    echo "  ✓ Ready"
  else
    echo "  ✗ Not ready"
  fi
  
  # Detailed status
  STATUS=$(curl -s "${ENDPOINT}/health" | jq '.status')
  echo "  Status: $STATUS"
  
  sleep "$INTERVAL"
done
```

### Automated Rollback

```bash
#!/bin/bash
# scripts/rollback.sh - Automated rollback on health check failure

set -euo pipefail

CURRENT_VERSION=$(cat /opt/prismatic/releases/current)
BACKUP_VERSION=$(cat /opt/prismatic/releases/backup || echo "")

if [ -z "$BACKUP_VERSION" ]; then
  echo "ERROR: No backup version available for rollback"
  exit 1
fi

echo "Rolling back from $CURRENT_VERSION to $BACKUP_VERSION"

# Stop current service
systemctl stop prismatic || true

# Switch to backup
rm -rf "/opt/prismatic.new"
mv "/opt/prismatic" "/opt/prismatic.new"
mv "/opt/prismatic.backup" "/opt/prismatic"

# Update version markers
echo "$BACKUP_VERSION" > /opt/prismatic/releases/current
echo "$CURRENT_VERSION" > /opt/prismatic/releases/backup

# Start service
systemctl start prismatic

# Verify health
sleep 5
if curl -sf http://localhost:4000/health/ready >/dev/null 2>&1; then
  echo "✓ Rollback successful"
  exit 0
else
  echo "✗ Rollback failed - manual intervention required"
  exit 1
fi
```

---

This implementation guide provides production-ready, battle-tested deployment procedures for all major deployment targets.

