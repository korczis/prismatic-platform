# Prismatic Platform - Release System

**Version**: 0.6.0  
**Updated**: 2026-05-30  
**Status**: Production Ready

---

## Overview

The Prismatic Platform uses **Elixir's built-in OTP Release system** to create self-contained, production-ready artifacts. This directory contains the release infrastructure including:

- **Configuration files** for multiple environments (dev, staging, prod)
- **Release scripts** (startup, migrations, health checks, etc.)
- **Build tools** (Makefile targets, shell scripts)
- **Deployment documentation** and troubleshooting guides
- **Validation utilities** for pre-deployment checks

---

## Quick Start

### Build a Production Release

```bash
# 1. Build the release
make release-build-prod

# 2. Create tarball
make release-tar

# 3. Validate artifact
make release-verify
./rel/scripts/release-validate.sh _build/prod/rel/prismatic

# 4. Install on target system
sudo ./rel/scripts/install-release.sh prismatic-0.6.0-*.tar.gz /opt/prismatic

# 5. Configure and start
cd /opt/prismatic
nano .env  # Edit database, secrets, etc.
bin/prismatic eval "Prismatic.Release.migrate()"
systemctl start prismatic
```

### Deploy via Docker

```bash
# Build Docker image
make release-docker

# Run container
docker run -d \
  -p 4000:4000 \
  -e DB_HOST=postgres \
  -e SECRET_KEY_BASE=$(openssl rand -base64 32) \
  -e LIVE_VIEW_SIGNING_SALT=$(openssl rand -base64 16) \
  prismatic:0.6.0

# Verify health
docker exec prismatic /app/bin/health
```

### Deploy to Kubernetes

See [DEPLOYMENT_GUIDE.md#method-3-kubernetes-deployment](./DEPLOYMENT_GUIDE.md#method-3-kubernetes-deployment)

---

## Directory Structure

```
rel/
├── config.exs                    # Release configuration (minimal)
├── env.exs.prod                  # Production runtime config
├── env.exs.staging               # Staging runtime config
├── env.exs.dev                   # Development runtime config
├── env.sh.eex                    # Erlang VM configuration template
├── migrate.sh                    # Database migration script
│
├── overlays/
│   └── bin/
│       ├── prismatic             # Main release executable
│       ├── migrate               # Migration runner
│       ├── status                # Status checker
│       ├── health                # Health endpoint checker
│       └── server                # Web server (if used)
│
├── systemd/
│   └── prismatic.service         # systemd service file
│
├── scripts/
│   ├── release-validate.sh       # Artifact validation
│   ├── install-release.sh        # Automated installation
│   └── release-integrity.sh      # Checksum verification
│
├── DEPLOYMENT_GUIDE.md           # Complete deployment guide
├── README.md                      # This file
└── RELEASE_NOTES.md              # Version-specific notes
```

---

## Configuration

### Build-Time vs Runtime Configuration

**Build-time** (`config/*.exs`): Compiled into BEAM files
```elixir
config :prismatic, debug_mode: true  # Baked into .beam
```

**Runtime** (`rel/env.exs.{prod,staging,dev}`): Loaded at startup
```elixir
config :prismatic, Prismatic.Repo,
  hostname: System.get_env("DB_HOST", "localhost")
```

### Environment-Specific Configuration

#### Production (`rel/env.exs.prod`)

- ✅ Minimal logging (`:info` level)
- ✅ Maximum performance tuning
- ✅ SSL required for external services
- ✅ Strict security headers
- ✅ Pool size: 25 connections

```bash
export MIX_ENV=prod
make release-build-prod
```

#### Staging (`rel/env.exs.staging`)

- ✅ Debug logging enabled (`:debug` level)
- ✅ HSTS disabled for testing
- ✅ Relaxed CSP for development/testing
- ✅ Pool size: 15 connections
- ✅ Mirrors production except debugging

```bash
export MIX_ENV=prod
make release-build-prod
# Then customize at runtime with STAGING-specific env vars
```

#### Development (`rel/env.exs.dev`)

- ✅ Verbose logging (everything)
- ✅ Live reloading
- ✅ Code reloading
- ✅ No SSL required
- ✅ LocalHost only

```bash
make release-build-dev
```

### Essential Environment Variables

All variables can be set via:
1. `.env` file (load with `source .env`)
2. Container environment variables
3. Kubernetes secrets
4. systemd EnvironmentFile

**Database**:
```bash
DB_HOST=postgres.example.com
DB_PORT=5432
DB_USER=prismatic
DB_PASSWORD=...               # REQUIRED
DB_NAME=prismatic_prod
DB_SSL=true
DB_CA_CERT_PATH=/etc/ssl/...
DB_POOL_SIZE=25               # Adjust per load
```

**Security**:
```bash
SECRET_KEY_BASE=...           # REQUIRED - generate: openssl rand -base64 32
LIVE_VIEW_SIGNING_SALT=...    # REQUIRED - generate: openssl rand -base64 16
```

**Network**:
```bash
PORT=4000
BIND_ADDR=0.0.0.0
URL_SCHEME=https
URL_HOST=prismatic.example.com
URL_PORT=443
```

**Optional**:
```bash
RELEASE_DISTRIBUTION=name     # For clustering
ERLANG_NODENAME=prismatic@...
RELEASE_COOKIE=...
OTLP_ENDPOINT=http://...      # OpenTelemetry
LOG_LEVEL=info
```

See `rel/overlays/.env.example` for complete template.

---

## Building Releases

### Full Release Build Process

```bash
# 1. Verify build environment
mix --version              # 1.17.0+
erl -version              # OTP 26+

# 2. Run quality checks
mix format --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test
mix check.doctrines

# 3. Build release
MIX_ENV=prod mix deps.get
MIX_ENV=prod mix compile
MIX_ENV=prod mix release prismatic

# 4. Create tarball for distribution
cd _build/prod/rel
tar -czf prismatic-0.6.0-$(date +%Y%m%d).tar.gz prismatic/
sha256sum prismatic-0.6.0-*.tar.gz > checksums.txt
cd -

# 5. Validate artifact
./rel/scripts/release-validate.sh _build/prod/rel/prismatic
```

### Using Makefile (Recommended)

```bash
# Build production release
make release-build-prod

# Create tarball
make release-tar

# Generate checksums
make release-checksum

# Validate all
make release-verify

# Pre-flight checks
make release-pre-flight

# Full release info
make release-info
```

---

## Deployment Methods

### 1. Manual Tarball Installation

```bash
# Extract on target system
sudo mkdir -p /opt/prismatic
sudo tar -xzf prismatic-0.6.0-*.tar.gz -C /opt/prismatic

# Run installation script
sudo ./rel/scripts/install-release.sh prismatic-0.6.0-*.tar.gz /opt/prismatic

# Configure and start
cd /opt/prismatic
sudo nano .env
sudo systemctl start prismatic
```

### 2. Docker Container

```bash
# Build image
docker build -f Dockerfile.release -t prismatic:0.6.0 .

# Run container
docker run -d \
  --name prismatic \
  -p 4000:4000 \
  -e DB_HOST=postgres \
  -e DB_PASSWORD=secret \
  -e SECRET_KEY_BASE=... \
  prismatic:0.6.0

# Check status
docker exec prismatic /app/bin/health
```

### 3. Kubernetes Deployment

```bash
# Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=db-password=secret \
  --from-literal=secret-key-base=$(openssl rand -base64 32)

# Deploy
kubectl apply -f k8s/deployment.yaml
kubectl rollout status deployment/prismatic

# Check health
kubectl exec deployment/prismatic -- /app/bin/health
```

### 4. Fly.io

```bash
# Deploy automatically
fly deploy

# Monitor
fly logs

# Check status
fly ssh console -C "/app/bin/health"
```

For detailed deployment steps, see [DEPLOYMENT_GUIDE.md](./DEPLOYMENT_GUIDE.md).

---

## Release Scripts

### `bin/prismatic` - Main Executable

```bash
# Start application
./bin/prismatic start

# Start with IEx shell
./bin/prismatic start_iex

# Connect to running node
./bin/prismatic remote

# Evaluate Elixir code
./bin/prismatic eval "Prismatic.Repo.all(Prismatic.User) |> length()"

# Run as daemon
./bin/prismatic daemon
```

### `bin/migrate` - Database Migrations

```bash
# Run all pending migrations
./bin/migrate

# Run migrations with diagnostics
./bin/migrate --verbose

# Rollback last migration
./bin/prismatic eval "Ecto.Migrator.down(Prismatic.Repo, 1)"
```

### `bin/status` - Application Status

```bash
# Check application health
./bin/status

# Exit codes:
#   0 = Running and healthy
#   1 = Not running
#   2 = Running but unhealthy
#   3 = Configuration error
```

### `bin/health` - Quick Health Check

```bash
# Minimal health check (for load balancers)
./bin/health

# Exit codes:
#   0 = Healthy
#   1 = Unhealthy
```

---

## Systemd Integration

### Service File

Located at: `/etc/systemd/system/prismatic.service`

```ini
[Unit]
Description=Prismatic Platform Release
After=network.target postgresql.service

[Service]
Type=notify
User=prismatic
WorkingDirectory=/opt/prismatic
EnvironmentFile=/opt/prismatic/.env
ExecStart=/opt/prismatic/bin/prismatic start
Restart=on-failure
RestartSec=10s
KillMode=process
TimeoutStopSec=30s

[Install]
WantedBy=multi-user.target
```

### Common Commands

```bash
# Start/stop/restart
sudo systemctl start prismatic
sudo systemctl stop prismatic
sudo systemctl restart prismatic

# Check status
sudo systemctl status prismatic

# View logs
sudo journalctl -u prismatic -f

# Enable auto-start on boot
sudo systemctl enable prismatic

# Disable auto-start
sudo systemctl disable prismatic
```

---

## Health Checks

### HTTP Health Endpoint

Application must expose `/health`:

```bash
curl -f http://localhost:4000/health
# HTTP 200: {"status":"ok","timestamp":"2026-05-30T..."}

curl -f http://localhost:4000/health || echo "Unhealthy"
```

### Script-Based Checks

```bash
# Quick check (exit 0 = healthy)
/opt/prismatic/bin/health

# Detailed status report
/opt/prismatic/bin/status

# Check database connectivity
/opt/prismatic/bin/prismatic eval "Prismatic.Repo.query!(\"SELECT 1\")"
```

### Orchestration Integration

**Docker**:
```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD /app/bin/health
```

**Kubernetes**:
```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 4000
  periodSeconds: 10
```

**systemd**:
```ini
HealthCheckCommand=/opt/prismatic/bin/health
```

---

## Troubleshooting

### Release Won't Start

```bash
# 1. Check logs
sudo journalctl -u prismatic -n 100

# 2. Verify configuration
/opt/prismatic/bin/prismatic eval "Application.get_all_env(:prismatic)" | jq '.'

# 3. Check database connectivity
/opt/prismatic/bin/prismatic eval "Prismatic.Repo.query!(\"SELECT 1\")"

# 4. Run pre-flight checks
make release-validate-env
make release-pre-flight
```

### Database Connection Issues

```bash
# Test database connectivity directly
psql -h $DB_HOST -U $DB_USER -d $DB_NAME

# Check pool status in running app
/opt/prismatic/bin/prismatic eval "
  Prismatic.Repo.pool_size() |> IO.inspect(label: \"Pool\")
"

# Increase pool size if exhausted
export DB_POOL_SIZE=40
systemctl restart prismatic
```

### Memory Issues

```bash
# Check Erlang memory
/opt/prismatic/bin/prismatic eval ":erlang.memory() |> Enum.each(&IO.inspect/1)"

# Force garbage collection
/opt/prismatic/bin/prismatic eval "erlang:garbage_collect()"

# Analyze process memory
/opt/prismatic/bin/prismatic eval "
  :erlang.processes()
  |> Enum.map(&{&1, Process.info(&1, :memory)})
  |> Enum.sort_by(fn {_, {:memory, size}} -> size end)
  |> Enum.reverse()
  |> Enum.take(10)
  |> Enum.each(&IO.inspect/1)
"
```

For more troubleshooting, see [DEPLOYMENT_GUIDE.md#troubleshooting](./DEPLOYMENT_GUIDE.md#troubleshooting).

---

## Performance Tuning

### Erlang VM Flags

Edit `rel/env.sh.eex`:

```bash
# CPU schedulers (match your hardware)
export ERL_SCHEDULERS=16      # For 16-core system

# Process limits
export ERL_MAX_PROCESSES=2097152

# Garbage collection (more frequent = lower memory, more GC pauses)
export ERL_FULLSWEEP_AFTER=10

# Memory allocator
export MALLOC_MMAP_MAX_=65530
```

### Database Pool Tuning

```bash
export DB_POOL_SIZE=25         # Default
export DB_QUEUE_TARGET=50      # ms before pool grows
export DB_QUEUE_INTERVAL=1000  # check interval (ms)
```

### Request Timeouts

```bash
export DB_TIMEOUT=15000        # Query timeout (ms)
export REQUEST_TIMEOUT=30000   # HTTP request timeout (ms)
```

---

## Rollback Procedures

### Quick Rollback

```bash
# 1. Keep previous release tarball
ls -lh prismatic-0.6.0-*.tar.gz

# 2. Stop current version
sudo systemctl stop prismatic

# 3. Restore previous version
cd /opt
sudo rm -rf prismatic-backup
sudo mv prismatic prismatic-new
sudo mv prismatic-backup prismatic

# 4. Start previous version
sudo systemctl start prismatic
```

### Blue-Green Deployment

```bash
# 1. Deploy to /opt/prismatic-green
sudo ./rel/scripts/install-release.sh prismatic-0.6.0.tar.gz /opt/prismatic-green

# 2. Test health
/opt/prismatic-green/bin/status

# 3. Switch systemd (update .env symlink)
sudo ln -sf /opt/prismatic-green /opt/prismatic
sudo systemctl restart prismatic

# 4. Keep /opt/prismatic-blue for quick rollback
```

---

## Common Tasks

### Generate Secure Secrets

```bash
# Generate SECRET_KEY_BASE (32 bytes, base64)
openssl rand -base64 32

# Generate LIVE_VIEW_SIGNING_SALT (16 bytes, base64)
openssl rand -base64 16

# Generate RELEASE_COOKIE (32 bytes, hex)
openssl rand -hex 16
```

### Run Database Migrations

```bash
# Run pending migrations
/opt/prismatic/bin/prismatic eval "Prismatic.Release.migrate()"

# Rollback last migration
/opt/prismatic/bin/prismatic eval "Ecto.Migrator.down(Prismatic.Repo, 1)"

# Check migration status
/opt/prismatic/bin/prismatic eval "Ecto.Migrator.migrations(Prismatic.Repo)"
```

### Execute Arbitrary Code

```bash
# Get user count
/opt/prismatic/bin/prismatic eval "Prismatic.Repo.aggregate(Prismatic.User, :count)"

# List all loaded applications
/opt/prismatic/bin/prismatic eval "Application.loaded_applications() |> Enum.each(&IO.inspect/1)"

# Check configuration
/opt/prismatic/bin/prismatic eval "Application.get_env(:prismatic, Prismatic.Repo) |> Enum.each(&IO.inspect/1)"
```

### Connect to Running Node (IEx)

```bash
# Connect to running prismatic@hostname node
/opt/prismatic/bin/prismatic remote

# Inside IEx shell
iex(prismatic@hostname)> Prismatic.Repo.all(Prismatic.User)
iex(prismatic@hostname)> Application.get_env(:prismatic, :version)
iex(prismatic@hostname)> exit
```

---

## Architecture

### Release Structure

```
prismatic-0.6.0/
├── bin/                        # Executable scripts
│   ├── prismatic              # Main entry point
│   ├── migrate                # Migration runner
│   └── status                 # Status checker
├── erts-13.0.0/              # Erlang Runtime System
│   └── bin/
│       ├── erl               # Erlang VM
│       └── beam.smp          # VM executable
├── lib/
│   ├── prismatic-0.6.0/      # Application BEAM files
│   ├── phoenix-1.7.0/        # Phoenix dependencies
│   └── ...                    # All vendored dependencies
├── releases/
│   └── 0.6.0/
│       ├── RELEASE.md        # Release notes
│       ├── start             # Boot script
│       ├── start_clean       # Clean boot
│       ├── start_iex         # IEx boot
│       ├── env.sh.eex        # Erlang configuration
│       └── runtime.exs       # Runtime configuration
└── priv/                      # Application assets & data
    ├── static/               # Web assets
    └── repo/
        └── migrations/       # Database migrations
```

### Configuration Loading

```
┌─ Compile-Time ──────────────────────────────────┐
│ config/config.exs                               │
│ config/{dev,test,prod}.exs                      │
│ (baked into .beam files)                        │
└─────────────────────────────────────────────────┘
                         │
                    mix compile
                         │
                         ▼
┌─ Release Build ──────────────────────────────────┐
│ Mix.Release (creates artifact)                   │
│ Includes ERTS + all .beam + dependencies        │
└─────────────────────────────────────────────────┘
                         │
                   (application starts)
                         │
                         ▼
┌─ Runtime Configuration ──────────────────────────┐
│ rel/env.exs.prod (via config_providers)         │
│ Reads environment variables                      │
│ Overrides compile-time config                   │
└─────────────────────────────────────────────────┘
                         │
                         ▼
        Application runs with final config
```

---

## Additional Resources

- **[DEPLOYMENT_GUIDE.md](./DEPLOYMENT_GUIDE.md)** - Complete deployment guide
- **[Elixir Release Docs](https://hexdocs.pm/mix/Mix.Tasks.Release.html)** - Official Mix.Release documentation
- **[Elixir Deployment Guide](https://hexdocs.pm/elixir/deployment.html)** - Best practices
- **[Erlang/OTP System Documentation](https://www.erlang.org/doc/)** - VM configuration
- **[Phoenix Deployment](https://hexdocs.pm/phoenix/1.7/deployment.html)** - Phoenix-specific guidance

---

## Support

For issues or questions about the release system:

1. Check [DEPLOYMENT_GUIDE.md#troubleshooting](./DEPLOYMENT_GUIDE.md#troubleshooting)
2. Review logs: `journalctl -u prismatic -f`
3. Run validation: `./rel/scripts/release-validate.sh _build/prod/rel/prismatic`
4. Check configuration: `/opt/prismatic/bin/prismatic eval "Application.get_all_env(:prismatic)"`

---

**Prismatic Platform Release Infrastructure v0.6.0**  
Maintained by: Tomáš Korcak (korczis)  
License: GHL
