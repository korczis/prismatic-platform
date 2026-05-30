# Prismatic Platform - Release Deployment Guide

**Version**: 0.6.0  
**Last Updated**: 2026-05-30  
**Target Environments**: Linux (amd64, aarch64), Docker, Kubernetes, Fly.io

---

## Table of Contents

1. [Overview](#overview)
2. [Pre-Deployment Checklist](#pre-deployment-checklist)
3. [Building Releases](#building-releases)
4. [Environment Configuration](#environment-configuration)
5. [Installation Methods](#installation-methods)
6. [Deployment Strategies](#deployment-strategies)
7. [Health Checks & Monitoring](#health-checks--monitoring)
8. [Troubleshooting](#troubleshooting)
9. [Rollback Procedures](#rollback-procedures)

---

## Overview

The Prismatic Platform uses **Elixir's built-in release system** (OTP releases) to create self-contained, production-ready artifacts. A release includes:

- **BEAM VM** (Erlang runtime)
- **All application code** (compiled .beam files)
- **All dependencies** (vendored)
- **Release scripts** (start, stop, status, eval, etc.)
- **Configuration loaders** (environment-based at runtime)

### Key Features

- **Zero downtime updates** via hot code reloading (with planning)
- **Environment isolation** (dev, staging, prod)
- **Distributed Erlang support** for clustering
- **Custom release scripts** for migrations, evaluation, etc.
- **Health check endpoints** for orchestration systems

---

## Pre-Deployment Checklist

Before building or deploying a release, verify:

- [ ] **Elixir & Erlang versions match requirements** (Elixir 1.17+, OTP 26+)
- [ ] **All tests pass**: `mix test`
- [ ] **Code quality gates pass**: `mix check.doctrines`
- [ ] **Database migrations exist**: `mix ecto.migrations`
- [ ] **Environment variables documented** in `.env.example`
- [ ] **Release version matches** in `mix.exs` (0.6.0)
- [ ] **Docker image tested** (if deploying via Docker)

### Validation Commands

```bash
# Verify build environment
mix --version          # Elixir 1.17.0
erl -version          # OTP 26+

# Run quality checks
mix format --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test
mix check.doctrines

# Validate pre-deployment requirements
make release-validate-env
make release-pre-flight
```

---

## Building Releases

### Build Production Release

```bash
# Build (creates _build/prod/rel/prismatic/)
make release-build-prod

# Create tarball for distribution
make release-tar

# Generate checksums
make release-checksum

# Verify integrity
make release-verify
```

### Build Staging Release

```bash
# Staging uses same build artifacts as production
# but different runtime configuration
MIX_ENV=prod mix release prismatic --overwrite

# Configuration loads from rel/env.exs.staging at runtime
```

### Build Development Release

```bash
# For local testing with dev environment
make release-build-dev

# Includes full debugging, slower startup
```

### Docker Release Build

```bash
# Build Docker image (requires Dockerfile.release)
make release-docker

# Tag and push
docker tag prismatic:0.6.0 your-registry/prismatic:0.6.0
docker push your-registry/prismatic:0.6.0
```

---

## Environment Configuration

### Configuration Hierarchy

1. **Compile-time** (`config/*.exs`): Elixir build environment
2. **Runtime** (`rel/env.exs.{prod,staging,dev}`): Loaded at startup via config providers
3. **Environment variables**: Override all configuration

### Required Environment Variables

#### Database

```bash
export DB_HOST=db.example.com
export DB_PORT=5432
export DB_USER=prismatic_user
export DB_PASSWORD=secure_password
export DB_NAME=prismatic_prod
export DB_SSL=true
export DB_CA_CERT_PATH=/etc/ssl/certs/ca-bundle.crt
```

#### Application

```bash
export SECRET_KEY_BASE=$(openssl rand -base64 32)
export LIVE_VIEW_SIGNING_SALT=$(openssl rand -base64 16)
export MIX_ENV=prod
export PORT=4000
export BIND_ADDR=0.0.0.0
```

#### Observability

```bash
export OTLP_ENDPOINT=http://otel-collector:4317
export LOG_LEVEL=info
```

#### Distribution (optional, for clustering)

```bash
export RELEASE_DISTRIBUTION=name
export ERLANG_NODENAME=prismatic@node1.example.com
export RELEASE_COOKIE=your-secure-cookie
```

### Setting Environment Variables

**Option 1: .env file**
```bash
# Create .env in release root
cat > /opt/prismatic/.env << EOF
export DB_HOST=db.example.com
export DB_PASSWORD=secure_password
export SECRET_KEY_BASE=$(openssl rand -base64 32)
EOF

# Load before starting
set -a; source /opt/prismatic/.env; set +a
```

**Option 2: System environment**
```bash
export DB_HOST=db.example.com
/opt/prismatic/bin/prismatic start
```

**Option 3: Docker**
```bash
docker run -e DB_HOST=db.example.com \
           -e DB_PASSWORD=secret \
           -e SECRET_KEY_BASE=... \
           prismatic:0.6.0
```

---

## Installation Methods

### Method 1: Manual Tarball Installation (Linux)

```bash
# 1. Extract release to target directory
sudo mkdir -p /opt/prismatic
sudo tar -xzf prismatic-0.6.0-20260530.tar.gz -C /opt/prismatic

# 2. Set permissions
sudo chown -R prismatic:prismatic /opt/prismatic
sudo chmod +x /opt/prismatic/bin/prismatic /opt/prismatic/bin/migrate /opt/prismatic/bin/health

# 3. Create environment file
sudo tee /opt/prismatic/.env > /dev/null << 'EOF'
export DB_HOST=db.example.com
export DB_USER=prismatic_user
export DB_PASSWORD=$(openssl rand -base64 16)
export DB_NAME=prismatic_prod
export SECRET_KEY_BASE=$(openssl rand -base64 32)
export LIVE_VIEW_SIGNING_SALT=$(openssl rand -base64 16)
export MIX_ENV=prod
export PORT=4000
EOF

# 4. Run migrations
sudo -u prismatic bash -c 'set -a; source /opt/prismatic/.env; set +a; /opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"'

# 5. Start application (via systemd, supervisor, etc.)
```

### Method 2: Docker Container Deployment

```bash
# 1. Build or pull image
docker pull your-registry/prismatic:0.6.0

# 2. Run container
docker run -d \
  --name prismatic \
  --restart always \
  -p 4000:4000 \
  -e DB_HOST=postgres.example.com \
  -e DB_PASSWORD=secret \
  -e SECRET_KEY_BASE=$(openssl rand -base64 32) \
  -e LIVE_VIEW_SIGNING_SALT=$(openssl rand -base64 16) \
  your-registry/prismatic:0.6.0

# 3. Check logs
docker logs -f prismatic

# 4. Run migrations
docker exec prismatic /app/bin/prismatic eval "Prismatic.Release.migrate()"
```

### Method 3: Kubernetes Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
spec:
  replicas: 3
  selector:
    matchLabels:
      app: prismatic
  template:
    metadata:
      labels:
        app: prismatic
    spec:
      containers:
      - name: prismatic
        image: your-registry/prismatic:0.6.0
        ports:
        - containerPort: 4000
        env:
        - name: MIX_ENV
          value: "prod"
        - name: DB_HOST
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: db-host
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: db-password
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: prismatic-secrets
              key: secret-key-base
        livenessProbe:
          httpGet:
            path: /health
            port: 4000
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /health
            port: 4000
          initialDelaySeconds: 10
          periodSeconds: 5
```

### Method 4: Fly.io Deployment

Fly.io automatically builds releases. Configure in `fly.toml`:

```toml
[build]
  builder = "heroku/buildpacks:20"
  builtin = "dockerfile"

[[services]]
  internal_port = 4000
  protocol = "tcp"

  [services.concurrency]
    hard_limit = 1000
    soft_limit = 800

[env]
  DB_SSL = "true"
  RELEASE_DISTRIBUTION = "name"
```

Deploy:
```bash
fly deploy
```

---

## Deployment Strategies

### Blue-Green Deployment

```bash
#!/bin/bash
# Deploy to inactive environment, then switch traffic

# 1. Deploy to "green" environment
GREEN_VERSION=0.6.0
docker pull your-registry/prismatic:$GREEN_VERSION
docker-compose -f docker-compose.green.yml up -d

# 2. Run smoke tests
./scripts/smoke-test.sh green

# 3. Switch traffic (via load balancer, DNS, etc.)
# Load balancer points from blue -> green

# 4. Keep blue environment running for quick rollback
# Wait 30 minutes, then decommission
```

### Rolling Deployment (Kubernetes)

```bash
# Update deployment image (kubectl handles rolling updates)
kubectl set image deployment/prismatic \
  prismatic=your-registry/prismatic:0.6.0 \
  --record

# Monitor rollout
kubectl rollout status deployment/prismatic
```

### Canary Deployment

```bash
# 1. Deploy new version to small % of traffic
# Use Istio, Flagger, or load balancer-based routing

# 2. Monitor metrics (error rate, latency, etc.)
# If healthy, gradually increase traffic

# 3. If unhealthy, automatically rollback
```

---

## Health Checks & Monitoring

### HTTP Health Check Endpoint

```bash
# Application must expose /health endpoint
curl -f http://localhost:4000/health

# Expected response: HTTP 200 OK
# {"status":"ok","timestamp":"2026-05-30T12:34:56Z"}
```

### Using Built-in Status Scripts

```bash
# Check application status
/opt/prismatic/bin/status

# Quick health check
/opt/prismatic/bin/health

# Output: OK (exit 0) or FAIL (exit 1)
```

### Health Check Configuration for Orchestration

**systemd**:
```ini
[Service]
ExecHealthCheck=/opt/prismatic/bin/health
HealthCheckCommand=/opt/prismatic/bin/health
```

**Docker**:
```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD /app/bin/health
```

**Kubernetes**:
```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 4000
  initialDelaySeconds: 30
  periodSeconds: 10
```

### Monitoring Metrics

Key metrics to collect:

- **HTTP response times** (p50, p95, p99)
- **Database query latency**
- **Process memory usage**
- **BEAM VM metrics** (process count, scheduler utilization)
- **Crash frequency**

Use OTEL exporter for centralized collection.

---

## Troubleshooting

### Release Won't Start

```bash
# 1. Check logs
journalctl -u prismatic -n 100
docker logs prismatic

# 2. Verify configuration
/opt/prismatic/bin/prismatic eval "Application.get_all_env(:prismatic)"

# 3. Check database connectivity
/opt/prismatic/bin/prismatic eval "Prismatic.Repo.query!(\"SELECT 1\")"

# 4. Run pre-flight checks
make release-validate-env
make release-pre-flight
```

### Database Migrations Fail

```bash
# 1. Check database connectivity
psql -h $DB_HOST -U $DB_USER -d $DB_NAME -c "SELECT 1"

# 2. Inspect migration status
/opt/prismatic/bin/prismatic eval "Ecto.Migrator.migrations(Prismatic.Repo)"

# 3. Run migrations manually
/opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"

# 4. Rollback last migration
/opt/prismatic/bin/prismatic eval "Ecto.Migrator.down(Prismatic.Repo, 1)"
```

### High Memory Usage

```bash
# 1. Check Erlang memory usage
/opt/prismatic/bin/prismatic eval ":erlang.memory()" | jq '.'

# 2. Force garbage collection
/opt/prismatic/bin/prismatic eval "erlang:garbage_collect()"

# 3. Analyze process memory
/opt/prismatic/bin/prismatic eval "
  Supervisor.which_children(:my_supervisor)
  |> Enum.map(fn {_, pid, _, _} -> {pid, process_info(pid, :memory)} end)
  |> Enum.sort_by(fn {_, {:memory, size}} -> size end)
  |> Enum.reverse()
  |> Enum.take(10)
"
```

### Connection Pool Exhausted

```bash
# Check pool status
/opt/prismatic/bin/prismatic eval "
  Prismatic.Repo.pool_size()
  |> IO.inspect(label: \"Pool Size\")
"

# Check active connections
/opt/prismatic/bin/prismatic eval "
  {:ok, _} = Application.ensure_all_started(:postgrex)
  Enum.count(Supervisor.which_children(:postgrex_pool))
"

# Solution: Increase DB_POOL_SIZE environment variable
export DB_POOL_SIZE=40
/opt/prismatic/bin/prismatic restart
```

---

## Rollback Procedures

### Quick Rollback to Previous Release

```bash
# 1. Keep previous release tarball available
ls -lh prismatic-0.6.0-*.tar.gz

# 2. Verify current version is broken
/opt/prismatic/bin/status

# 3. Stop current application
systemctl stop prismatic
# OR: docker stop prismatic
# OR: kubectl delete pod prismatic-xxx

# 4. Extract previous version
cd /opt
sudo rm -rf prismatic-backup
sudo mv prismatic prismatic-backup
sudo mkdir -p prismatic
sudo tar -xzf prismatic-0.6.0-20260515.tar.gz -C prismatic

# 5. Start previous version
systemctl start prismatic
# OR: docker run ... previous-version
# OR: kubectl apply -f previous-deployment.yaml

# 6. Verify rollback
/opt/prismatic/bin/status
```

### Scheduled Rollback with Health Check

```bash
#!/bin/bash
set -e

NEW_VERSION=$1
WAIT_TIME=${2:-300}  # Wait 5 minutes before rollback

# Deploy new version
deploy_version "$NEW_VERSION"

# Monitor health
for i in $(seq 1 $((WAIT_TIME/10))); do
  if ! /opt/prismatic/bin/health; then
    echo "Health check failed - initiating rollback"
    rollback_to_previous_version
    exit 1
  fi
  sleep 10
done

echo "New version stable - rollback window closed"
```

---

## Advanced Operations

### Hot Code Reload (Zero-Downtime Updates)

```bash
# 1. Build new release with same version
MIX_ENV=prod mix release prismatic --overwrite

# 2. Extract to temporary directory
mkdir -p /tmp/prismatic-update
tar -xzf prismatic-0.6.0.tar.gz -C /tmp/prismatic-update

# 3. Reload code on running node
/opt/prismatic/bin/prismatic eval "
  # Copy compiled beams to running node
  File.cp_r!(\"/tmp/prismatic-update/lib\", \"/opt/prismatic/lib\", force: true)
  
  # Force code reload
  Application.ensure_all_started(:prismatic)
"
```

### Remote Node Connection (IEx)

```bash
# Connect to running Erlang node
/opt/prismatic/bin/prismatic remote

# Inside IEx shell
iex(prismatic@hostname)> Prismatic.Repo.all(Prismatic.User)
iex(prismatic@hostname)> Application.get_env(:prismatic, :version)
```

### Performance Tuning

Adjust Erlang flags in `rel/env.sh.eex`:

```bash
# Increase scheduler count for high-concurrency workloads
export ERL_SCHEDULERS=16

# Increase maximum processes
export ERL_MAX_PROCESSES=2097152

# Tune garbage collection
export ERL_FULLSWEEP_AFTER=10
```

---

## Summary

This guide covers:

- **Building** releases with `mix release`
- **Configuring** environments via runtime variables
- **Installing** via tarball, Docker, Kubernetes
- **Deploying** with various strategies (blue-green, rolling, canary)
- **Monitoring** health and performance
- **Troubleshooting** common issues
- **Rolling back** to previous versions

For more details, see the [Elixir Release documentation](https://hexdocs.pm/mix/Mix.Tasks.Release.html).
