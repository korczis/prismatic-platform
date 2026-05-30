# Prismatic Platform - Release Handbook

## Overview

This handbook provides comprehensive guidance for building, deploying, and operating Prismatic Platform releases in production, staging, and development environments.

**Version**: 0.6.0  
**Last Updated**: 2026-05-30  
**Platform**: Elixir/OTP 1.17+

## Table of Contents

1. [Quick Start](#quick-start)
2. [Release Structure](#release-structure)
3. [Building Releases](#building-releases)
4. [Deployment Guide](#deployment-guide)
5. [Configuration](#configuration)
6. [Operations](#operations)
7. [Troubleshooting](#troubleshooting)
8. [Best Practices](#best-practices)

---

## Quick Start

### Start Application

```bash
# Extract release tar.gz
tar xzf _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz -C /opt/prismatic

# Set environment variables
export PRISMATIC_HOME=/opt/prismatic
export PORT=4000
export DB_HOST=localhost
export DB_PORT=5432
export DB_USER=postgres
export DB_PASSWORD=secret
export DB_NAME=prismatic_prod
export SECRET_KEY_BASE=$(openssl rand -base64 32)

# Start application
/opt/prismatic/bin/prismatic start
```

### Validate Release

```bash
# Pre-startup validation
/opt/prismatic/bin/validate

# Runtime status check
/opt/prismatic/bin/status

# Detailed diagnostics
/opt/prismatic/bin/status --detailed

# Continuous monitoring
/opt/prismatic/bin/status --watch
```

### Run Migrations

```bash
/opt/prismatic/bin/migrate
```

---

## Release Structure

### Directory Layout

```
/opt/prismatic/
├── bin/                          # Release CLI entry points
│   ├── prismatic                 # Main executable
│   ├── migrate                   # Database migration runner
│   ├── health                    # Health check probe
│   ├── status                    # Status & diagnostics
│   ├── eval                      # Elixir code executor
│   └── validate                  # Pre-startup validator
├── erts-XX.X.X/                  # Erlang Runtime System (embedded)
│   ├── bin/
│   │   ├── erl                   # Erlang VM
│   │   ├── erl_call              # RPC client
│   │   └── ...
│   └── lib/
├── lib/                          # Application BEAM files
│   ├── prismatic-0.6.0/          # Main application
│   ├── prismatic_web-0.6.0/      # Web frontend
│   ├── prismatic_api-0.6.0/      # API service
│   └── ... (all dependencies)
├── releases/
│   ├── 0.6.0/
│   │   ├── start.boot            # Boot script
│   │   ├── start_iex.boot        # Interactive shell boot
│   │   ├── start_clean.boot      # Clean VM boot (eval mode)
│   │   ├── sys.config            # System configuration
│   │   └── vm.args               # VM arguments
│   ├── start_erl.data            # Version metadata
│   └── ...
├── rel/
│   ├── env.exs.prod              # Production config template
│   ├── env.exs.staging           # Staging config template
│   └── env.exs.dev               # Development config template
├── priv/                         # Application resources
│   ├── static/                   # Static assets
│   ├── repo/migrations/          # Database migrations
│   └── ...
├── .env                          # Runtime environment variables (optional)
├── logs/                         # Application logs (created at startup)
└── var/                          # Application state (created at startup)
```

### Key Files

| File | Purpose | Permissions |
|------|---------|-------------|
| `bin/prismatic` | Main executable | `755` (executable) |
| `bin/migrate` | Migration runner | `755` (executable) |
| `bin/status` | Status checker | `755` (executable) |
| `bin/validate` | Validator | `755` (executable) |
| `.env` | Runtime env vars | `600` (readable by app only) |
| `erts-*/bin/erl` | Erlang VM | `755` (executable) |
| `releases/*/start.boot` | Boot script | `644` (readable) |

---

## Building Releases

### Prerequisites

- Elixir 1.17+
- OTP 26+
- Mix 1.17+
- (Optional) Make 4.0+

### Build Production Release

Using Mix:

```bash
# Set environment
export MIX_ENV=prod

# Clean previous build
mix clean

# Compile dependencies
mix deps.get
mix deps.compile

# Compile application
mix compile

# Build release (includes ERTS, strips BEAM files, creates tarball)
mix release

# Output: _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz
```

Using Make (if Makefile configured):

```bash
make release-prod
```

Using Just (preferred):

```bash
just release-prod
```

### Build Staging Release

```bash
export MIX_ENV=staging
mix release
```

### Build Development Release

```bash
export MIX_ENV=dev
mix release
```

### Tarball Contents

The release tarball contains everything needed to run the application:

```bash
tar tzf _build/prod/rel/prismatic/releases/0.6.0/prismatic-0.6.0.tar.gz | head -30
# bin/
# bin/prismatic
# bin/migrate
# bin/status
# erts-26.0/
# erts-26.0/bin/erl
# lib/
# lib/prismatic-0.6.0/
# lib/prismatic_web-0.6.0/
# releases/
# releases/0.6.0/start.boot
# releases/0.6.0/sys.config
# priv/
# priv/static/
# ...
```

---

## Deployment Guide

### Pre-Deployment Checklist

- [ ] Release builds successfully without errors
- [ ] All tests pass (`mix test`)
- [ ] Quality gates satisfied (`mix quality`)
- [ ] Doctrine compliance verified (`mix check.doctrines`)
- [ ] Database migrations reviewed and backward-compatible
- [ ] Disk space available (minimum 500MB)
- [ ] Secrets/credentials configured
- [ ] Load balancer health check endpoints configured
- [ ] Monitoring/alerting systems ready

### Deployment Steps

#### 1. Extract Release

```bash
# Create target directory
mkdir -p /opt/prismatic

# Extract tarball
tar xzf prismatic-0.6.0.tar.gz -C /opt/prismatic

# Fix permissions
chmod -R 755 /opt/prismatic/bin
chmod 600 /opt/prismatic/.env  # If using .env file

# Create log and var directories
mkdir -p /opt/prismatic/logs /opt/prismatic/var
chmod 755 /opt/prismatic/logs /opt/prismatic/var
```

#### 2. Configure Environment

Create `.env` file with production secrets:

```bash
cat > /opt/prismatic/.env <<EOF
# Application
SECRET_KEY_BASE=$(openssl rand -base64 32)
PORT=4000
BIND_ADDR=0.0.0.0

# Database
DB_HOST=db.example.com
DB_PORT=5432
DB_USER=prismatic_prod
DB_PASSWORD=<SECURE_PASSWORD>
DB_NAME=prismatic_prod
DB_POOL_SIZE=25
DB_SSL=true
DB_CA_CERT_PATH=/etc/ssl/certs/ca-bundle.crt

# Web
URL_SCHEME=https
URL_HOST=platform.example.com
URL_PORT=443

# Clustering (if applicable)
RELEASE_DISTRIBUTION=sname
RELEASE_NODE=prismatic@platform1.local
RELEASE_COOKIE=<SECURE_COOKIE>

# Observability
OTLP_ENDPOINT=http://localhost:4317

# External services
ANTHROPIC_API_KEY=sk-ant-...
OPENAI_API_KEY=sk-...
EOF

chmod 600 /opt/prismatic/.env
```

#### 3. Validate Release

```bash
export PRISMATIC_HOME=/opt/prismatic
/opt/prismatic/bin/validate
```

Expected output:
```
[✅] All validations passed (release is ready to start)
```

#### 4. Run Migrations

```bash
export PRISMATIC_HOME=/opt/prismatic
/opt/prismatic/bin/migrate
```

#### 5. Start Application

For systemd:

```bash
systemctl start prismatic
```

For manual startup:

```bash
export PRISMATIC_HOME=/opt/prismatic
/opt/prismatic/bin/prismatic start
```

#### 6. Verify Startup

```bash
# Check status
/opt/prismatic/bin/status

# Expected output:
# [✅] Process Running
# [✅] HTTP Endpoint
# [✅] Database Connectivity
```

### Rolling Deployment (Zero-Downtime)

Using load balancer:

```bash
# 1. Drain connections from node
curl -X POST http://lb.example.com/admin/drain?node=platform1

# 2. Wait for existing connections to close
sleep 30

# 3. Stop application
systemctl stop prismatic

# 4. Deploy new release
tar xzf prismatic-0.6.0.tar.gz -C /opt/prismatic

# 5. Run migrations (if needed)
/opt/prismatic/bin/migrate

# 6. Start new version
systemctl start prismatic

# 7. Verify health
for i in {1..30}; do
  if /opt/prismatic/bin/status >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# 8. Re-enable in load balancer
curl -X POST http://lb.example.com/admin/drain?node=platform1&drain=false
```

---

## Configuration

### Environment Variables

**Required:**
- `SECRET_KEY_BASE` - Phoenix secret key (min 32 bytes, base64)
- `DB_HOST` - PostgreSQL hostname
- `DB_USER` - PostgreSQL username
- `DB_PASSWORD` - PostgreSQL password
- `DB_NAME` - PostgreSQL database name

**Optional with defaults:**
- `PORT` (default: 4000) - HTTP listen port
- `BIND_ADDR` (default: 0.0.0.0) - HTTP bind address
- `DB_PORT` (default: 5432) - PostgreSQL port
- `DB_POOL_SIZE` (default: 25) - Connection pool size
- `DB_SSL` (default: true) - Require SSL for database
- `URL_SCHEME` (default: https) - Web URL scheme
- `URL_HOST` (default: localhost) - Web hostname
- `URL_PORT` (default: 443) - Web port (in URLs)
- `RELEASE_ENV` (default: prod) - Environment (prod/staging/dev)
- `RELEASE_NODE` (default: prismatic@127.0.0.1) - Erlang node name
- `RELEASE_COOKIE` (auto-generated) - Erlang cookie
- `SHUTDOWN_TIMEOUT` (default: 30000) - Graceful shutdown timeout (ms)

### Runtime Configuration Files

#### `rel/env.exs.prod` (Production)

Loaded at boot time, overrides compile-time config:

```elixir
# Minimal logging, optimized for performance
config :logger, level: :info

# Database with high pool size and queue management
config :prismatic, Prismatic.Repo,
  pool_size: 25,
  queue_target: 50,
  queue_interval: 1000
```

#### `rel/env.exs.staging` (Staging)

Mirrors production but with debugging:

```elixir
# Debug logging for troubleshooting
config :logger, level: :debug

# Same database config as production
config :prismatic, Prismatic.Repo,
  pool_size: 15,
  queue_target: 75
```

#### `rel/env.exs.dev` (Development)

Loose config for rapid iteration:

```elixir
# Full debug logging
config :logger, level: :debug

# Minimal pool for local development
config :prismatic, Prismatic.Repo,
  pool_size: 10,
  hostname: "localhost"
```

---

## Operations

### Starting Application

**Foreground (console output):**

```bash
/opt/prismatic/bin/prismatic start
```

Press `Ctrl+C` to stop.

**Background (daemon):**

```bash
/opt/prismatic/bin/prismatic daemon
```

**Interactive shell:**

```bash
/opt/prismatic/bin/prismatic start_iex
```

### Stopping Application

**Graceful shutdown (30s timeout):**

```bash
/opt/prismatic/bin/prismatic stop
```

**With custom timeout:**

```bash
SHUTDOWN_TIMEOUT=60000 /opt/prismatic/bin/prismatic stop
```

**Force kill (if necessary):**

```bash
pkill -9 -f "beam.smp.*prismatic"
```

### Status & Health

**Quick status:**

```bash
/opt/prismatic/bin/status
```

**Detailed diagnostics:**

```bash
/opt/prismatic/bin/status --detailed
```

**Machine-readable JSON:**

```bash
/opt/prismatic/bin/status --json
```

**Continuous monitoring:**

```bash
/opt/prismatic/bin/status --watch
```

### Health Check

For load balancers and monitoring systems:

```bash
/opt/prismatic/bin/health
```

Exit codes:
- `0` = Healthy
- `1` = Unhealthy

### Evaluating Elixir Code

**One-shot evaluation in clean VM:**

```bash
/opt/prismatic/bin/eval "IO.puts('Hello from Prismatic')"
```

**Database operations:**

```bash
/opt/prismatic/bin/eval "Prismatic.Release.migrate()"
/opt/prismatic/bin/eval "Prismatic.Release.seed()"
```

**Checking status programmatically:**

```bash
/opt/prismatic/bin/eval "Enum.each(Process.list(), &IO.inspect/1)"
```

### Connecting to Running Node

**Interactive debugging:**

```bash
/opt/prismatic/bin/prismatic remote

# IEx prompt appears, can execute Elixir interactively
iex(prismatic@localhost)1> Enum.count(Process.list())
247
```

### Database Migrations

**Run pending migrations:**

```bash
/opt/prismatic/bin/migrate
```

**Manual migration with eval:**

```bash
/opt/prismatic/bin/eval "Prismatic.Release.migrate()"
```

### Log Inspection

**Follow logs (if running in foreground):**

```bash
/opt/prismatic/bin/prismatic start 2>&1 | tee /var/log/prismatic.log
```

**View logs from systemd:**

```bash
journalctl -u prismatic -f
```

**View logs from nohup daemon:**

```bash
tail -f /opt/prismatic/logs/daemon.log
```

---

## Troubleshooting

### Application Won't Start

**Check release integrity:**

```bash
/opt/prismatic/bin/validate
```

**Verify boot files exist:**

```bash
ls -la /opt/prismatic/releases/0.6.0/
# Should show: start.boot, sys.config, vm.args
```

**Check ERTS:**

```bash
ls -la /opt/prismatic/erts-*/bin/erl
# Should be executable
```

**Test Erlang VM:**

```bash
/opt/prismatic/erts-*/bin/erl -version
```

### Port Already in Use

```bash
# Find process using port
lsof -i :4000

# Change port via environment variable
PORT=4001 /opt/prismatic/bin/prismatic start
```

### Database Connection Failing

**Test database connectivity:**

```bash
psql -h $DB_HOST -U $DB_USER -d $DB_NAME -c "SELECT 1"
```

**Check database credentials in .env:**

```bash
grep "^DB_" /opt/prismatic/.env
```

**Test from release:**

```bash
/opt/prismatic/bin/eval "
  case Ecto.Adapters.Postgres.Connection.connect(
    hostname: System.get_env('DB_HOST'),
    port: String.to_integer(System.get_env('DB_PORT', '5432')),
    username: System.get_env('DB_USER'),
    password: System.get_env('DB_PASSWORD'),
    database: System.get_env('DB_NAME'),
    timeout: 5000
  ) do
    {:ok, _pid} -> IO.puts('Connected!')
    {:error, err} -> IO.inspect(err)
  end
"
```

### Secret Key Base Error

```
Missing configuration for key :secret_key_base
```

**Solution:**

```bash
# Generate new secret
openssl rand -base64 32

# Add to .env
echo "SECRET_KEY_BASE=$(openssl rand -base64 32)" >> /opt/prismatic/.env
```

### Out of Memory

**Check memory usage:**

```bash
/opt/prismatic/bin/status --detailed
```

**Increase VM memory limit:**

```bash
# In releases/0.6.0/vm.args
+hms 512
+hms 128
+hmbs 32
```

**Reduce connection pool:**

```bash
# In .env
DB_POOL_SIZE=10  # Instead of 25
```

### Slow Startup

**Check what's slow:**

```bash
time /opt/prismatic/bin/prismatic start &
sleep 10
/opt/prismatic/bin/status

# Check logs for lengthy operations
tail -50 /var/log/prismatic.log
```

**Common causes:**
- Database migrations taking long time
- Seed data loading
- Dependency compilation

---

## Best Practices

### Security

1. **Secure Secret Key Base**
   ```bash
   # Use cryptographically strong random value
   openssl rand -base64 32
   ```

2. **Protect .env File**
   ```bash
   chmod 600 /opt/prismatic/.env
   chown app:app /opt/prismatic/.env
   ```

3. **Use SSL/TLS**
   ```bash
   URL_SCHEME=https
   DB_SSL=true
   ```

4. **Limit Network Exposure**
   ```bash
   BIND_ADDR=10.0.1.5  # Specific internal IP
   ```

### Performance

1. **Optimize Database Pool**
   ```bash
   DB_POOL_SIZE=25        # Per CPU core
   DB_QUEUE_TARGET=50     # Prevent overload
   DB_QUEUE_INTERVAL=1000 # Check frequency
   ```

2. **Enable Protocol Consolidation**
   - Configured in mix.exs for production
   - Speeds up protocol dispatch by 10-20%

3. **Strip BEAM Files**
   - Configured in mix.exs
   - Reduces release size by 20-30%

4. **Use HTTP Keep-Alive**
   - Configured in release
   - Reuse connections for 60 seconds

### Reliability

1. **Graceful Shutdown**
   ```bash
   SHUTDOWN_TIMEOUT=30000  # 30 seconds for connections to drain
   ```

2. **Health Checks**
   - Configure load balancer to check `/health` every 30s
   - Remove node if health check fails 3x consecutively

3. **Monitoring**
   - Log aggregation (send logs to centralized system)
   - Metrics export (Prometheus/OpenTelemetry)
   - Alert on errors, slow requests, resource usage

4. **Backup Database**
   ```bash
   # Daily automated backup
   pg_dump -h $DB_HOST -U $DB_USER $DB_NAME | gzip > backup-$(date +%Y%m%d).sql.gz
   ```

### Operability

1. **Use Systemd Unit**
   ```ini
   [Unit]
   Description=Prismatic Platform
   After=network.target

   [Service]
   Type=simple
   User=app
   WorkingDirectory=/opt/prismatic
   EnvironmentFile=/opt/prismatic/.env
   ExecStart=/opt/prismatic/bin/prismatic start
   Restart=on-failure
   RestartSec=5s

   [Install]
   WantedBy=multi-user.target
   ```

2. **Structured Logging**
   - Use JSON format for easy parsing
   - Include request IDs, user IDs, timestamps
   - Route to centralized logging system

3. **Metrics & Observability**
   - Export Prometheus metrics on `/metrics`
   - Export OpenTelemetry traces to OTLP endpoint
   - Monitor: memory, CPU, DB connections, request latency

4. **Keep Release Clean**
   - Remove old release tarballs: `rm _build/prod/rel/prismatic/releases/0.5.0`
   - Clean mix cache: `rm -rf _build/prod`

---

## Additional Resources

- [Elixir Release Documentation](https://hexdocs.pm/mix/1.17/Mix.Tasks.Release.html)
- [OTP System Design Principles](https://www.erlang.org/doc/design_principles/users_guide.html)
- [Phoenix Deployment Guides](https://hexdocs.pm/phoenix/deployment.html)
- [Prismatic Platform Documentation](https://github.com/korczis/prismatic-platform)

---

**Questions?** Contact: korczis@gmail.com  
**Version**: 0.6.0  
**Last Updated**: 2026-05-30
