# Deployment Guide - Prismatic IR/PVM

Complete deployment guide for the Prismatic IR/PVM (Intermediate Representation & Process Virtual Machine) service.

## Table of Contents

- [Overview](#overview)
- [Local Development](#local-development)
- [Docker Deployment](#docker-deployment)
- [Fly.io Staging](#flyio-staging-deployment)
- [Fly.io Production](#flyio-production-deployment)
- [Troubleshooting](#troubleshooting)

---

## Overview

Prismatic IR/PVM is a backend service that provides:
- IR (Intermediate Representation) generation from natural language
- PVM (Process Virtual Machine) execution engine
- Workflow compilation and optimization
- Integration with LLM providers (Anthropic, OpenAI)
- MCP (Model Context Protocol) support

**Architecture**: Backend service (no HTTP endpoints), communicates via internal networking

---

## Local Development

### Quick Start

```bash
# 1. Copy environment template
cp .env.example .env

# 2. Edit .env and add your API keys
vim .env  # Add ANTHROPIC_API_KEY or OPENAI_API_KEY

# 3. Start development environment
./scripts/dev/docker-up.sh

# 4. Run tests
mix test

# 5. Start interactive shell
iex -S mix
```

### Manual Setup (Without Docker)

```bash
# Install dependencies
mix deps.get

# Create and migrate database
mix ecto.create
mix ecto.migrate

# Run tests
mix test

# Start the service
mix run --no-halt
```

### Resetting Development Environment

```bash
# Complete reset (removes database, volumes, build artifacts)
./scripts/dev/docker-reset.sh

# Then start fresh
./scripts/dev/docker-up.sh
```

---

## Docker Deployment

### Development Docker Compose

```bash
# Start all services
docker-compose up

# Start in detached mode
docker-compose up -d

# View logs
docker-compose logs -f ir_pvm

# Stop services
docker-compose down

# Stop and remove volumes
docker-compose down -v
```

### Production Docker Build

```bash
# Build production image
docker build -t prismatic-ir-pvm:latest -f Dockerfile .

# Run production container
docker run -d \
  --name ir-pvm \
  -e DATABASE_URL="postgresql://user:pass@host/db" \
  -e ANTHROPIC_API_KEY="your-key" \
  -p 4000:4000 \
  prismatic-ir-pvm:latest

# Check health
docker exec ir-pvm /usr/local/bin/healthcheck

# View logs
docker logs -f ir-pvm

# Stop container
docker stop ir-pvm
```

---

## Fly.io Staging Deployment

### First Time Setup

```bash
# 1. Install Fly CLI
curl -L https://fly.io/install.sh | sh

# 2. Login to Fly.io
flyctl auth login

# 3. Create app
flyctl apps create prismatic-ir-pvm-staging

# 4. Create PostgreSQL database
flyctl postgres create \
  --name prismatic-ir-pvm-staging-db \
  --region iad \
  --initial-cluster-size 1 \
  --vm-size shared-cpu-1x \
  --volume-size 10

# 5. Attach database to app
flyctl postgres attach prismatic-ir-pvm-staging-db \
  --app prismatic-ir-pvm-staging

# 6. Set secrets
flyctl secrets set \
  ANTHROPIC_API_KEY="***REMOVED***" \
  OPENAI_API_KEY="***REMOVED***" \
  RELEASE_COOKIE="$(openssl rand -hex 32)" \
  --app prismatic-ir-pvm-staging

# 7. Create persistent volume
flyctl volumes create ir_pvm_staging_data \
  --region iad \
  --size 3 \
  --app prismatic-ir-pvm-staging
```

### Deploy to Staging

```bash
# Deploy
flyctl deploy --config fly.staging.toml

# Check status
flyctl status --config fly.staging.toml

# View logs
flyctl logs --config fly.staging.toml

# SSH into machine
flyctl ssh console --config fly.staging.toml

# Run remote IEx console
flyctl ssh console --config fly.staging.toml -C "/app/bin/prismatic_ir_pvm remote"
```

### Run Migrations on Staging

```bash
# Option 1: Via SSH
flyctl ssh console --config fly.staging.toml -C "/app/bin/migrate"

# Option 2: Via release command (automatic on deploy)
# Uncomment release_command in fly.staging.toml
```

---

## Fly.io Production Deployment

### First Time Setup

```bash
# 1. Create production app
flyctl apps create prismatic-ir-pvm-production

# 2. Create production PostgreSQL (high availability)
flyctl postgres create \
  --name prismatic-ir-pvm-production-db \
  --region iad \
  --initial-cluster-size 2 \
  --vm-size dedicated-cpu-2x \
  --volume-size 50

# 3. Attach database
flyctl postgres attach prismatic-ir-pvm-production-db \
  --app prismatic-ir-pvm-production

# 4. Set production secrets
flyctl secrets set \
  ANTHROPIC_API_KEY="***REMOVED***" \
  OPENAI_API_KEY="***REMOVED***" \
  RELEASE_COOKIE="$(openssl rand -hex 32)" \
  --app prismatic-ir-pvm-production

# 5. Create production volume
flyctl volumes create ir_pvm_production_data \
  --region iad \
  --size 10 \
  --app prismatic-ir-pvm-production
```

### Deploy to Production

```bash
# Deploy with rolling strategy (zero downtime)
flyctl deploy --config fly.production.toml

# Monitor deployment
flyctl status --config fly.production.toml

# View logs
flyctl logs --config fly.production.toml
```

### Production Operations

```bash
# Scale horizontally
flyctl scale count 3 --config fly.production.toml

# Scale vertically
flyctl scale vm dedicated-cpu-4x --config fly.production.toml
flyctl scale memory 8192 --config fly.production.toml

# Create backup
flyctl volumes snapshots create ir_pvm_production_data \
  --app prismatic-ir-pvm-production

# List snapshots
flyctl volumes snapshots list ir_pvm_production_data \
  --app prismatic-ir-pvm-production

# Restore from snapshot
flyctl volumes create ir_pvm_production_data_restore \
  --snapshot-id <snapshot-id> \
  --app prismatic-ir-pvm-production
```

---

## Configuration

### Environment Variables

Required:
- `DATABASE_URL` - PostgreSQL connection string
- `ANTHROPIC_API_KEY` or `OPENAI_API_KEY` - LLM API keys

Optional:
- `POOL_SIZE` - Database pool size (default: 10)
- `LLM_PROVIDER` - LLM provider (anthropic, openai, local, ollama)
- `LLM_MAX_RETRIES` - Max retry attempts (default: 3)
- `LLM_TIMEOUT_MS` - Request timeout (default: 30000)
- `MCP_ENABLED` - Enable MCP integration (default: true)
- `LOG_LEVEL` - Logging level (debug, info, warn, error)
- `TELEMETRY_ENABLED` - Enable telemetry (default: true)

### Clustering

For multi-instance deployments:

```bash
# Set in environment
RELEASE_DISTRIBUTION=name
RELEASE_NODE=prismatic_ir_pvm@<ip-address>
RELEASE_COOKIE=<secure-random-cookie>
DNS_CLUSTER_QUERY=<app-name>.internal
```

---

## Monitoring

### Health Checks

```bash
# Docker
docker exec ir-pvm /usr/local/bin/healthcheck

# Fly.io
flyctl ssh console --config fly.staging.toml -C "/usr/local/bin/healthcheck"

# Remote IEx
flyctl ssh console --config fly.staging.toml -C "/app/bin/prismatic_ir_pvm remote"
```

### Logs

```bash
# Docker
docker logs -f ir-pvm

# Fly.io
flyctl logs --config fly.staging.toml

# Follow specific log level
flyctl logs --config fly.staging.toml | grep "ERROR"
```

### Metrics

```elixir
# From IEx console
:observer.start()

# Check application info
Application.started_applications()

# Check database connections
PrismaticIrPvm.Repo.query("SELECT count(*) FROM pg_stat_activity")
```

---

## Troubleshooting

### Common Issues

#### Database Connection Fails

```bash
# Check database status (Fly.io)
flyctl postgres db list --app prismatic-ir-pvm-staging-db

# Check connection from app
flyctl ssh console --config fly.staging.toml -C "env | grep DATABASE"
```

#### Service Won't Start

```bash
# Check logs
flyctl logs --config fly.staging.toml

# Common issues:
# - Missing secrets (API keys)
# - Database not attached
# - Volume not mounted
# - Insufficient memory
```

#### Migrations Fail

```bash
# Run migrations manually
flyctl ssh console --config fly.staging.toml -C "/app/bin/migrate"

# Rollback if needed
flyctl ssh console --config fly.staging.toml \
  -C "/app/bin/prismatic_ir_pvm eval 'PrismaticIrPvm.Release.rollback(PrismaticIrPvm.Repo, 20240101000000)'"
```

#### Out of Memory

```bash
# Check current memory usage
flyctl ssh console --config fly.staging.toml -C "free -h"

# Scale up memory
flyctl scale memory 4096 --config fly.staging.toml

# Or use larger VM
flyctl scale vm dedicated-cpu-2x --config fly.staging.toml
```

### Support Commands

```bash
# Get app info
flyctl info --config fly.staging.toml

# Check VM resources
flyctl ssh console --config fly.staging.toml -C "top -b -n 1"

# Check disk usage
flyctl ssh console --config fly.staging.toml -C "df -h"

# Restart app
flyctl apps restart --config fly.staging.toml

# Force redeploy
flyctl deploy --config fly.staging.toml --force
```

---

## Security Considerations

1. **Secrets Management**
   - Never commit API keys to version control
   - Use Fly.io secrets for production
   - Rotate secrets regularly

2. **Database Security**
   - Use strong passwords
   - Enable SSL for database connections
   - Regular backups

3. **Network Security**
   - Service runs on internal network only
   - No public HTTP endpoints
   - Communicate via Fly.io private networking

4. **Container Security**
   - Runs as non-root user
   - Minimal Alpine base image
   - Regular security updates

---

## Performance Tuning

### Database Pool

```elixir
# config/runtime.exs
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
  queue_target: 5000,
  queue_interval: 1000
```

### VM Tuning

```bash
# Increase file descriptors
ulimit -n 65536

# Tune Erlang VM
export ERL_AFLAGS="+K true +A 32 +SDio 32"
```

### Resource Recommendations

| Environment | CPU | Memory | Storage | Instances |
|-------------|-----|--------|---------|-----------|
| Development | 1   | 1GB    | 3GB     | 1         |
| Staging     | 1-2 | 2-4GB  | 3-10GB  | 1-2       |
| Production  | 2-4 | 4-8GB  | 10-50GB | 2-3       |

---

## Continuous Deployment

### GitHub Actions

```yaml
name: Deploy to Staging

on:
  push:
    branches: [develop]

env:
  FLY_API_TOKEN: ${{ secrets.FLY_API_TOKEN }}

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: superfly/flyctl-actions/setup-flyctl@master
      - run: flyctl deploy --remote-only --config fly.staging.toml
```

### GitLab CI

```yaml
deploy:staging:
  stage: deploy
  image: flyio/flyctl:latest
  script:
    - flyctl deploy --remote-only --config fly.staging.toml
  only:
    - develop
  environment:
    name: staging
    url: https://prismatic-ir-pvm-staging.fly.dev
```

---

## Additional Resources

- [Fly.io Documentation](https://fly.io/docs/)
- [Elixir Release Documentation](https://hexdocs.pm/mix/Mix.Tasks.Release.html)
- [PostgreSQL Best Practices](https://www.postgresql.org/docs/current/index.html)
- [Docker Multi-Stage Builds](https://docs.docker.com/build/building/multi-stage/)

---

**Last Updated**: 2024-11-14
**Maintainer**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
