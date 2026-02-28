# Production Configuration Guide - Prismatic IR/PVM

## Overview

This document provides comprehensive production configuration guidelines for deploying the Prismatic IR/PVM service to production environments.

## Table of Contents

- [Production Architecture](#production-architecture)
- [Configuration Management](#configuration-management)
- [Performance Tuning](#performance-tuning)
- [Security Configuration](#security-configuration)
- [Monitoring](#monitoring-and-observability)
- [Capacity Planning](#capacity-planning)
- [High Availability](#high-availability)

---

## Production Architecture

### Recommended Infrastructure

**Minimum Production Setup**:
```
┌─────────────────────────────────────────┐
│  Fly.io Production Environment          │
├─────────────────────────────────────────┤
│                                         │
│  ┌──────────────────────────────────┐  │
│  │  Application Instances (2+)      │  │
│  │  - VM: dedicated-cpu-2x          │  │
│  │  - Memory: 4GB each              │  │
│  │  - Regions: Primary + Secondary  │  │
│  └──────────────────────────────────┘  │
│                                         │
│  ┌──────────────────────────────────┐  │
│  │  PostgreSQL Cluster (HA)         │  │
│  │  - Primary + Replica             │  │
│  │  - VM: dedicated-cpu-2x          │  │
│  │  - Storage: 50GB+ SSD            │  │
│  └──────────────────────────────────┘  │
│                                         │
│  ┌──────────────────────────────────┐  │
│  │  Persistent Volume               │  │
│  │  - Size: 10GB+ per instance      │  │
│  │  - Encrypted: Yes                │  │
│  └──────────────────────────────────┘  │
│                                         │
└─────────────────────────────────────────┘
```

**Scaling Strategy**:
- **Horizontal**: 2-5 application instances
- **Vertical**: Scale up to dedicated-cpu-4x + 8GB RAM as needed
- **Database**: Dedicated HA cluster with read replicas
- **Storage**: Expandable volumes with automatic backups

---

## Configuration Management

### Environment Variables (Production)

**Required Configuration**:

```bash
# Database
DATABASE_URL=postgresql://user:password@host:port/database
POOL_SIZE=20                    # Higher for production traffic
DATABASE_SSL=true
DATABASE_TIMEOUT_MS=30000

# Application
SECRET_KEY_BASE=<64-char-hex>   # Generate with: mix phx.gen.secret
RELEASE_COOKIE=<32-char-hex>    # Generate with: openssl rand -hex 32
PHX_HOST=prismatic-ir-pvm-production.fly.dev
PORT=4000

# LLM Configuration
LLM_PROVIDER=anthropic          # Primary: anthropic, openai
ANTHROPIC_API_KEY=sk-ant-...    # Production API key
OPENAI_API_KEY=sk-...           # Backup API key
LLM_MAX_RETRIES=3
LLM_TIMEOUT_MS=60000            # Higher timeout for production
LLM_RATE_LIMIT_PER_MINUTE=100   # Production limits

# Cache Configuration
CACHE_TTL_SECONDS=300           # 5 minutes default
CACHE_MAX_SIZE=10000            # 10K entries per node
CACHE_CLEANUP_INTERVAL_MS=60000 # 1 minute

# MCP Configuration
MCP_ENABLED=true
MCP_TIMEOUT_MS=30000
MCP_MAX_RETRIES=3

# Telemetry & Monitoring
TELEMETRY_ENABLED=true
LOG_LEVEL=info                  # info for production (not debug)
SENTRY_DSN=https://...          # Error tracking
APPSIGNAL_PUSH_API_KEY=...      # APM (if using)

# Clustering (for multi-region)
RELEASE_DISTRIBUTION=name
RELEASE_NODE=ir_pvm@<region>.internal
DNS_CLUSTER_QUERY=prismatic-ir-pvm-production.internal

# Feature Flags
MAINTENANCE_MODE=false
ENABLE_DEBUG_ROUTES=false       # Always false in production
```

**Setting Secrets (Fly.io)**:

```bash
# Set production secrets
flyctl secrets set \
  SECRET_KEY_BASE="$(mix phx.gen.secret)" \
  RELEASE_COOKIE="$(openssl rand -hex 32)" \
  ANTHROPIC_API_KEY="sk-ant-production-key" \
  OPENAI_API_KEY="sk-production-key" \
  SENTRY_DSN="https://your-sentry-dsn" \
  --app prismatic-ir-pvm-production

# Verify secrets (without exposing values)
flyctl secrets list --app prismatic-ir-pvm-production
```

### Configuration File (config/prod.exs)

```elixir
import Config

# Database configuration
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  url: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "20"),
  queue_target: 5000,
  queue_interval: 1000,
  timeout: String.to_integer(System.get_env("DATABASE_TIMEOUT_MS") || "30000"),
  ssl: System.get_env("DATABASE_SSL") == "true",
  ssl_opts: [
    verify: :verify_peer,
    cacerts: :public_key.cacerts_get(),
    customize_hostname_check: [
      match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
    ]
  ],
  # Connection parameters
  connect_timeout: 30_000,
  handshake_timeout: 30_000,
  # Automatic connection retries
  after_connect: {PrismaticIrPvm.Repo, :after_connect, []}

# LLM configuration
config :prismatic_ir_pvm, :llm,
  provider: System.get_env("LLM_PROVIDER") || "anthropic",
  anthropic_api_key: System.get_env("ANTHROPIC_API_KEY"),
  openai_api_key: System.get_env("OPENAI_API_KEY"),
  max_retries: String.to_integer(System.get_env("LLM_MAX_RETRIES") || "3"),
  timeout_ms: String.to_integer(System.get_env("LLM_TIMEOUT_MS") || "60000"),
  rate_limit_per_minute: String.to_integer(System.get_env("LLM_RATE_LIMIT_PER_MINUTE") || "100")

# Cache configuration
config :prismatic_ir_pvm, :cache,
  ttl_seconds: String.to_integer(System.get_env("CACHE_TTL_SECONDS") || "300"),
  max_size: String.to_integer(System.get_env("CACHE_MAX_SIZE") || "10000"),
  cleanup_interval_ms: String.to_integer(System.get_env("CACHE_CLEANUP_INTERVAL_MS") || "60000")

# MCP configuration
config :prismatic_ir_pvm, :mcp,
  enabled: System.get_env("MCP_ENABLED") == "true",
  timeout_ms: String.to_integer(System.get_env("MCP_TIMEOUT_MS") || "30000"),
  max_retries: String.to_integer(System.get_env("MCP_MAX_RETRIES") || "3")

# Telemetry configuration
config :prismatic_ir_pvm, :telemetry,
  enabled: System.get_env("TELEMETRY_ENABLED") == "true",
  sentry_dsn: System.get_env("SENTRY_DSN"),
  environment: :prod

# Logger configuration
config :logger,
  level: String.to_atom(System.get_env("LOG_LEVEL") || "info"),
  backends: [:console, Sentry.LoggerBackend]

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :tenant_id, :user_id]
```

---

## Performance Tuning

### Database Optimization

**Connection Pooling**:

```elixir
# Adjust based on load:
# - Low traffic: pool_size = 10
# - Medium traffic: pool_size = 20
# - High traffic: pool_size = 50

# Formula: pool_size = (number_of_app_instances * 20)
# For 2 instances: 2 * 20 = 40 total connections
```

**Query Optimization Checklist**:

1. **Ensure Indexes Exist**:
   ```sql
   -- Critical indexes for performance
   CREATE INDEX IF NOT EXISTS ir_cases_tenant_id_updated_at_index
   ON ir_cases (tenant_id, updated_at DESC);

   CREATE INDEX IF NOT EXISTS ir_cases_tenant_id_status_updated_at_index
   ON ir_cases (tenant_id, status, updated_at DESC);

   CREATE INDEX IF NOT EXISTS executions_case_id_index
   ON executions (case_id);

   CREATE INDEX IF NOT EXISTS executions_tenant_id_status_index
   ON executions (tenant_id, status);
   ```

2. **Enable Query Logging** (temporarily for analysis):
   ```elixir
   # config/prod.exs
   config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
     log: :info  # Change to :debug for query analysis
   ```

3. **Monitor Slow Queries**:
   ```sql
   -- Enable pg_stat_statements
   CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

   -- Find slow queries
   SELECT
     query,
     mean_exec_time,
     calls,
     total_exec_time
   FROM pg_stat_statements
   WHERE mean_exec_time > 100  -- Queries taking >100ms
   ORDER BY mean_exec_time DESC
   LIMIT 20;
   ```

### ETS Cache Tuning

**Cache Configuration**:

```elixir
# lib/prismatic_ir_pvm/cache.ex
defmodule PrismaticIrPvm.Cache do
  use GenServer

  @default_ttl 300_000        # 5 minutes in ms
  @max_cache_size 10_000      # Maximum entries
  @cleanup_interval 60_000    # Cleanup every minute

  # Production settings based on memory:
  # - 4GB RAM: max_size = 10,000 entries (~40MB)
  # - 8GB RAM: max_size = 50,000 entries (~200MB)
  # - 16GB RAM: max_size = 100,000 entries (~400MB)
end
```

**Cache Hit Rate Monitoring**:

```elixir
# Check cache effectiveness
PrismaticIrPvm.Cache.stats()

# Expected output:
# %{
#   hits: 8500,
#   misses: 1500,
#   hit_rate: 0.85,  # Target: >80%
#   size: 5432,
#   evictions: 234
# }
```

### Erlang VM Tuning

**VM Flags** (set in Dockerfile or fly.toml):

```bash
# Increase scheduler threads (match CPU cores)
export ERL_AFLAGS="+K true +A 32 +SDio 32"

# Increase max processes (default 262144)
export ERL_AFLAGS="$ERL_AFLAGS +P 1000000"

# Increase ETS tables limit
export ERL_AFLAGS="$ERL_AFLAGS +e 100000"

# Tune garbage collection
export ERL_AFLAGS="$ERL_AFLAGS +hms 32M +hmbs 16M"
```

**Memory Limits**:

```elixir
# config/prod.exs
config :prismatic_ir_pvm,
  # Limit overall memory usage
  max_memory_mb: 3500  # Leave 500MB for OS on 4GB VM
```

---

## Security Configuration

### SSL/TLS Configuration

**Database SSL**:

```elixir
# config/prod.exs
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacerts: :public_key.cacerts_get(),
    customize_hostname_check: [
      match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
    ],
    # Additional security
    versions: [:"tlsv1.2", :"tlsv1.3"],
    ciphers: [
      "ECDHE-ECDSA-AES256-GCM-SHA384",
      "ECDHE-RSA-AES256-GCM-SHA384",
      "ECDHE-ECDSA-AES128-GCM-SHA256",
      "ECDHE-RSA-AES128-GCM-SHA256"
    ]
  ]
```

### API Key Management

**Best Practices**:

1. **Rotate API Keys Regularly**:
   ```bash
   # Rotate quarterly
   flyctl secrets set \
     ANTHROPIC_API_KEY="new-production-key" \
     --app prismatic-ir-pvm-production
   ```

2. **Use Separate Keys per Environment**:
   - Development: development-specific key
   - Staging: staging-specific key
   - Production: production-specific key

3. **Monitor API Usage**:
   ```elixir
   # Track API costs
   defmodule PrismaticIrPvm.LLM.Telemetry do
     def handle_event([:llm, :api_call, :complete], measurements, metadata, _config) do
       # Log costs, track budgets
       cost = calculate_cost(measurements.tokens, metadata.model)
       track_monthly_spend(cost)
     end
   end
   ```

### Network Security

**Firewall Rules** (Fly.io):

```bash
# Only allow internal network access
# IR/PVM service does NOT expose public HTTP endpoints

# fly.toml
[http_service]
  internal_port = 4000
  force_https = true
  # No public HTTP service - internal only
```

**Access Control**:

```elixir
# Ensure multi-tenant isolation
defmodule PrismaticIrPvm.Auth do
  def authorize_tenant_access(user, tenant_id) do
    if user.tenant_id == tenant_id do
      :ok
    else
      {:error, :unauthorized}
    end
  end
end
```

---

## Monitoring and Observability

### Telemetry Events

**Key Metrics to Track**:

```elixir
# lib/prismatic_ir_pvm/telemetry.ex
defmodule PrismaticIrPvm.Telemetry do
  def setup do
    :telemetry.attach_many(
      "prismatic-ir-pvm-metrics",
      [
        # Database metrics
        [:prismatic_ir_pvm, :repo, :query],

        # Cache metrics
        [:prismatic_ir_pvm, :cache, :hit],
        [:prismatic_ir_pvm, :cache, :miss],

        # LLM metrics
        [:prismatic_ir_pvm, :llm, :api_call, :start],
        [:prismatic_ir_pvm, :llm, :api_call, :stop],
        [:prismatic_ir_pvm, :llm, :api_call, :exception],

        # Execution metrics
        [:prismatic_ir_pvm, :execution, :start],
        [:prismatic_ir_pvm, :execution, :complete],
        [:prismatic_ir_pvm, :execution, :error]
      ],
      &handle_event/4,
      nil
    )
  end
end
```

### Health Checks

**Comprehensive Health Endpoint**:

```elixir
# lib/prismatic_ir_pvm/health.ex
defmodule PrismaticIrPvm.Health do
  def check do
    checks = [
      database: check_database(),
      cache: check_cache(),
      llm: check_llm(),
      disk: check_disk_space(),
      memory: check_memory()
    ]

    status = if Enum.all?(checks, fn {_, s} -> s == :ok end), do: :healthy, else: :degraded

    %{
      status: status,
      checks: checks,
      timestamp: DateTime.utc_now()
    }
  end

  defp check_database do
    case PrismaticIrPvm.Repo.query("SELECT 1", [], timeout: 5000) do
      {:ok, _} -> :ok
      {:error, _} -> :error
    end
  rescue
    _ -> :error
  end

  defp check_cache do
    case PrismaticIrPvm.Cache.stats() do
      %{hit_rate: rate} when rate > 0.5 -> :ok
      _ -> :degraded
    end
  end
end
```

**Monitoring Dashboards**:

1. **Fly.io Metrics**:
   ```bash
   # View metrics
   flyctl dashboard metrics --app prismatic-ir-pvm-production
   ```

2. **Custom Metrics** (Prometheus/Grafana):
   ```elixir
   # Export to Prometheus
   config :prismatic_ir_pvm, PrismaticIrPvmWeb.Telemetry,
     metrics: [
       # Database
       last_value("vm.memory.total", unit: :byte),
       counter("prismatic_ir_pvm.repo.query.total_time", unit: :millisecond),

       # Cache
       counter("prismatic_ir_pvm.cache.hits.count"),
       counter("prismatic_ir_pvm.cache.misses.count"),

       # LLM
       distribution("prismatic_ir_pvm.llm.api_call.duration", unit: :millisecond),
       counter("prismatic_ir_pvm.llm.api_call.tokens.count")
     ]
   ```

### Logging

**Production Logging Configuration**:

```elixir
# config/prod.exs
config :logger,
  level: :info,  # Never use :debug in production
  backends: [:console, Sentry.LoggerBackend],
  compile_time_purge_matching: [
    [level_lower_than: :info]
  ]

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [
    :request_id,
    :tenant_id,
    :user_id,
    :execution_id,
    :case_id
  ]
```

**Structured Logging**:

```elixir
# Use structured logging for better observability
Logger.info("Execution started",
  execution_id: execution.id,
  case_id: execution.case_id,
  tenant_id: execution.tenant_id,
  estimated_duration_ms: 5000
)
```

---

## Capacity Planning

### Resource Requirements by Load

**Low Traffic** (1-10 concurrent users):
- Instances: 1-2
- VM: shared-cpu-1x, 1GB RAM
- Database: shared-cpu-1x, 10GB storage
- Estimated cost: ~$40-60/month

**Medium Traffic** (10-100 concurrent users):
- Instances: 2-3
- VM: dedicated-cpu-2x, 4GB RAM
- Database: dedicated-cpu-2x, 50GB storage
- Estimated cost: ~$150-200/month

**High Traffic** (100-1000 concurrent users):
- Instances: 3-5
- VM: dedicated-cpu-4x, 8GB RAM
- Database: dedicated-cpu-4x (HA), 100GB storage
- Estimated cost: ~$500-700/month

### Scaling Triggers

**Horizontal Scaling** (add instances):
```bash
# Scale up
flyctl scale count 3 --app prismatic-ir-pvm-production

# Auto-scaling rules
if avg_cpu > 70% for 5min:
  scale_up()
if avg_cpu < 30% for 15min:
  scale_down()
```

**Vertical Scaling** (bigger VMs):
```bash
# Scale VM size
flyctl scale vm dedicated-cpu-4x --app prismatic-ir-pvm-production

# Scale memory
flyctl scale memory 8192 --app prismatic-ir-pvm-production
```

### Database Scaling

**Read Replicas**:
```bash
# Add read replica for heavy read workloads
flyctl postgres create-replica \
  --app prismatic-ir-pvm-production-db \
  --region sjc  # Different region for redundancy
```

**Storage Expansion**:
```bash
# Expand volume
flyctl volumes extend <volume-id> --size 100 \
  --app prismatic-ir-pvm-production
```

---

## High Availability

### Multi-Region Deployment

**Recommended Setup**:

**Primary Region**: `iad` (US East)
**Secondary Region**: `sjc` (US West)

```bash
# Deploy to multiple regions
flyctl regions set iad sjc --app prismatic-ir-pvm-production

# Verify regions
flyctl regions list --app prismatic-ir-pvm-production
```

### Automatic Failover

**Database HA**:
```bash
# PostgreSQL cluster with automatic failover
flyctl postgres create \
  --name prismatic-ir-pvm-production-db \
  --initial-cluster-size 2 \
  --region iad \
  --vm-size dedicated-cpu-2x

# Verify HA status
flyctl postgres db list --app prismatic-ir-pvm-production-db
```

**Application HA**:
```toml
# fly.production.toml
[http_service]
  min_machines_running = 2  # Always keep 2 instances running

[[vm]]
  cpu_kind = "dedicated"
  cpus = 2
  memory_mb = 4096
```

### Disaster Recovery

**Backup Strategy**:

1. **Automated Database Backups**:
   ```bash
   # Fly.io automatic snapshots (daily)
   flyctl postgres backup list --app prismatic-ir-pvm-production-db

   # Create manual snapshot
   flyctl postgres backup create --app prismatic-ir-pvm-production-db
   ```

2. **Backup Retention**:
   - Daily: 7 days
   - Weekly: 4 weeks
   - Monthly: 12 months

3. **Backup Testing**:
   ```bash
   # Test restore quarterly
   flyctl postgres backup restore <snapshot-id> \
     --target prismatic-ir-pvm-test-db
   ```

**Recovery Time Objectives (RTO)**:
- Database failure: <5 minutes (automatic failover)
- Region failure: <10 minutes (multi-region)
- Complete disaster: <2 hours (restore from backup)

**Recovery Point Objectives (RPO)**:
- Database: <5 minutes (continuous replication)
- Files: <24 hours (daily backups)

---

## Cost Optimization

### Resource Efficiency

**Auto-stop Machines** (staging only):
```toml
# fly.staging.toml
[http_service]
  auto_stop_machines = "suspend"
  auto_start_machines = true
```

**Right-sizing VMs**:
```bash
# Monitor resource usage
flyctl dashboard metrics --app prismatic-ir-pvm-production

# If CPU < 30% consistently, downsize VM
flyctl scale vm dedicated-cpu-1x
```

### LLM Cost Management

**Rate Limiting**:
```elixir
# config/prod.exs
config :prismatic_ir_pvm, :llm,
  rate_limit_per_minute: 100,  # Prevent runaway costs
  max_tokens: 4096,             # Limit response size
  cache_responses: true         # Cache identical requests
```

**Cost Tracking**:
```elixir
# Track monthly LLM spend
defmodule PrismaticIrPvm.LLM.CostTracker do
  def track_call(provider, model, tokens) do
    cost = calculate_cost(provider, model, tokens)
    increment_monthly_spend(cost)

    if monthly_spend() > budget_limit() do
      alert_finance_team()
    end
  end
end
```

---

## Production Checklist

### Pre-Deployment

- [ ] All environment variables configured
- [ ] Secrets set in Fly.io
- [ ] Database provisioned and tested
- [ ] SSL certificates configured
- [ ] Monitoring dashboards created
- [ ] Health checks implemented
- [ ] Backup strategy defined
- [ ] Disaster recovery plan documented
- [ ] Performance benchmarks established
- [ ] Security audit completed

### Deployment

- [ ] Database migrations tested in staging
- [ ] Zero-downtime deployment strategy confirmed
- [ ] Rollback procedure documented
- [ ] Team notified of deployment window
- [ ] Monitoring alerts configured
- [ ] On-call rotation established

### Post-Deployment

- [ ] Health checks passing
- [ ] All instances running
- [ ] Database connections healthy
- [ ] Logs showing no errors
- [ ] Metrics within expected ranges
- [ ] API endpoints responsive
- [ ] Backup verification completed
- [ ] Performance baseline recorded

---

**Last Updated**: 2025-11-14
**Maintainer**: DELTA Squad - Production Deployment Team
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
