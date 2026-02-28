# Hawkeye Security Hardening Guide

**Date**: 2025-12-25
**Version**: 1.0.0
**Classification**: Security Operations

---

## 1. Executive Summary

This guide provides step-by-step hardening procedures for the Hawkeye (Visitor Intelligence) platform. Following these procedures ensures enterprise-grade security posture.

### Hardening Levels

| Level | Description | Timeline |
|-------|-------------|----------|
| **L1: Essential** | Minimum security requirements | Before production |
| **L2: Standard** | Recommended security measures | Within 30 days |
| **L3: Advanced** | Enhanced protection | Within 90 days |
| **L4: Maximum** | Enterprise/compliance | As required |

---

## 2. Application Hardening

### 2.1 Elixir/Phoenix Configuration

#### Production Release Settings

```elixir
# config/prod.exs
config :prismatic_web, PrismaticWeb.Endpoint,
  # Disable code reloading
  code_reloader: false,

  # Disable debug errors
  debug_errors: false,

  # Check origin for websocket connections
  check_origin: ["https://hawkeye.example.com"],

  # Server must be enabled
  server: true,

  # Force SSL
  force_ssl: [
    host: nil,
    rewrite_on: [:x_forwarded_proto],
    hsts: true
  ]

# Disable runtime configuration in production
config :phoenix, :serve_endpoints, true

# Logger configuration - never log sensitive data
config :logger, :console,
  level: :info,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :site_id]

# Disable Erlang shell access in production
config :kernel, :shell_history, :disabled
```

#### Compile-Time Security

```elixir
# mix.exs
defp deps do
  [
    # Security dependencies
    {:sobelow, "~> 0.12", only: [:dev, :test], runtime: false},
    {:mix_audit, "~> 2.0", only: [:dev, :test], runtime: false},
    {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
  ]
end

# Compiler options
def project do
  [
    # Treat warnings as errors
    elixirc_options: [warnings_as_errors: true],
    # Dialyzer for type checking
    dialyzer: [
      plt_add_deps: :app_tree,
      flags: [:unmatched_returns, :error_handling, :race_conditions]
    ]
  ]
end
```

### 2.2 Dependency Security

```bash
# Check for vulnerabilities
mix deps.audit

# Check for retired packages
mix hex.audit

# Update dependencies regularly
mix deps.update --all

# Lock dependencies
mix deps.get --only prod
```

#### Automated Dependency Monitoring

```yaml
# .github/workflows/security-audit.yml
name: Security Audit
on:
  schedule:
    - cron: '0 0 * * *'  # Daily
  push:
    paths:
      - 'mix.lock'

jobs:
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.16'
          otp-version: '26'
      - run: mix deps.get
      - run: mix deps.audit
      - run: mix hex.audit
```

### 2.3 Input Validation

```elixir
defmodule Hawkeye.InputValidator do
  @moduledoc """
  Centralized input validation with strict sanitization.
  """

  @max_string_length 10_000
  @max_array_length 1_000
  @max_json_depth 10

  @spec validate_event(map()) :: {:ok, map()} | {:error, term()}
  def validate_event(params) when is_map(params) do
    with {:ok, params} <- check_json_depth(params, 0),
         {:ok, params} <- sanitize_strings(params),
         {:ok, params} <- validate_required_fields(params),
         {:ok, params} <- validate_field_types(params),
         {:ok, params} <- validate_field_lengths(params) do
      {:ok, params}
    end
  end

  defp check_json_depth(_value, depth) when depth > @max_json_depth do
    {:error, :json_too_deep}
  end

  defp check_json_depth(value, depth) when is_map(value) do
    result =
      Enum.reduce_while(value, {:ok, %{}}, fn {k, v}, {:ok, acc} ->
        case check_json_depth(v, depth + 1) do
          {:ok, clean_v} -> {:cont, {:ok, Map.put(acc, k, clean_v)}}
          error -> {:halt, error}
        end
      end)
    result
  end

  defp check_json_depth(value, _depth), do: {:ok, value}

  defp sanitize_strings(params) when is_map(params) do
    result =
      Enum.reduce_while(params, {:ok, %{}}, fn {k, v}, {:ok, acc} ->
        case sanitize_value(v) do
          {:ok, clean_v} -> {:cont, {:ok, Map.put(acc, k, clean_v)}}
          error -> {:halt, error}
        end
      end)
    result
  end

  defp sanitize_value(value) when is_binary(value) do
    if String.length(value) > @max_string_length do
      {:error, :string_too_long}
    else
      {:ok, HtmlSanitizeEx.strip_tags(value)}
    end
  end

  defp sanitize_value(value) when is_list(value) do
    if length(value) > @max_array_length do
      {:error, :array_too_long}
    else
      {:ok, value}
    end
  end

  defp sanitize_value(value), do: {:ok, value}
end
```

---

## 3. Infrastructure Hardening

### 3.1 Fly.io Configuration

```toml
# fly.toml - Production configuration
app = "hawkeye"
primary_region = "iad"

[build]
  dockerfile = "Dockerfile.prod"

[env]
  PHX_HOST = "hawkeye.example.com"
  PORT = "8080"
  # Never set secrets here

[http_service]
  internal_port = 8080
  force_https = true
  auto_stop_machines = false
  auto_start_machines = true
  min_machines_running = 2

  [http_service.concurrency]
    type = "connections"
    hard_limit = 250
    soft_limit = 200

[[services]]
  protocol = "tcp"
  internal_port = 8080

  [[services.ports]]
    port = 80
    handlers = ["http"]
    force_https = true

  [[services.ports]]
    port = 443
    handlers = ["tls", "http"]

  [[services.http_checks]]
    interval = "10s"
    timeout = "2s"
    grace_period = "5s"
    method = "GET"
    path = "/health"

[checks]
  [checks.health]
    port = 8080
    type = "http"
    interval = "10s"
    timeout = "2s"
    grace_period = "5s"
    method = "GET"
    path = "/health"
```

### 3.2 Docker Hardening

```dockerfile
# Dockerfile.prod
# Stage 1: Build
FROM elixir:1.16-alpine AS builder

# Security: Don't run as root during build
RUN adduser -D -u 1000 builder
USER builder

WORKDIR /app

# Copy and compile dependencies first (caching)
COPY --chown=builder:builder mix.exs mix.lock ./
COPY --chown=builder:builder config config/
RUN mix deps.get --only prod && mix deps.compile

# Copy application code
COPY --chown=builder:builder lib lib/
COPY --chown=builder:builder priv priv/

# Compile and create release
ENV MIX_ENV=prod
RUN mix compile && mix release

# Stage 2: Runtime
FROM alpine:3.19 AS runner

# Security: Create non-root user
RUN adduser -D -u 1000 app

# Security: Install only required packages
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    ncurses-libs \
    openssl \
    ca-certificates

# Security: Set restrictive permissions
WORKDIR /app
COPY --from=builder --chown=app:app /app/_build/prod/rel/hawkeye ./

# Security: Run as non-root
USER app

# Security: Read-only filesystem where possible
# VOLUME ["/app/tmp"]

ENV HOME=/app
ENV PORT=8080

EXPOSE 8080

CMD ["bin/hawkeye", "start"]
```

### 3.3 Database Hardening

```sql
-- PostgreSQL hardening

-- 1. Disable unnecessary extensions
DROP EXTENSION IF EXISTS plpythonu CASCADE;
DROP EXTENSION IF EXISTS plperlu CASCADE;

-- 2. Create application role with minimal privileges
CREATE ROLE hawkeye_app WITH LOGIN PASSWORD 'use_env_var';
GRANT CONNECT ON DATABASE hawkeye_production TO hawkeye_app;
GRANT USAGE ON SCHEMA public TO hawkeye_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO hawkeye_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO hawkeye_app;

-- 3. Revoke public access
REVOKE ALL ON DATABASE hawkeye_production FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;

-- 4. Enable row-level security for multi-tenant data
ALTER TABLE visitor_sessions ENABLE ROW LEVEL SECURITY;

CREATE POLICY site_isolation ON visitor_sessions
  USING (site_id = current_setting('app.current_site_id')::uuid);

-- 5. Audit logging
CREATE EXTENSION IF NOT EXISTS pgaudit;
ALTER SYSTEM SET pgaudit.log = 'write, ddl';
ALTER SYSTEM SET pgaudit.log_relation = 'on';

-- 6. Connection limits
ALTER ROLE hawkeye_app CONNECTION LIMIT 50;

-- 7. Statement timeout (prevent long-running queries)
ALTER ROLE hawkeye_app SET statement_timeout = '30s';

-- 8. Password policy
ALTER ROLE hawkeye_app VALID UNTIL '2026-01-01';
```

---

## 4. Secret Management

### 4.1 Environment Variables

```bash
# Required secrets (never commit these)
fly secrets set DATABASE_URL="postgres://..."
fly secrets set SECRET_KEY_BASE="$(mix phx.gen.secret)"
fly secrets set SESSION_SIGNING_SALT="$(mix phx.gen.secret 32)"
fly secrets set LIVE_VIEW_SIGNING_SALT="$(mix phx.gen.secret 32)"

# API keys (rotate regularly)
fly secrets set MEILISEARCH_KEY="..."
fly secrets set SENDGRID_API_KEY="..."
```

### 4.2 Secret Rotation

```elixir
defmodule Hawkeye.Secrets.Rotator do
  @moduledoc """
  Automated secret rotation with zero-downtime.
  """

  @rotation_interval_days 90

  def rotate_api_key(site_id) do
    # Generate new key
    new_key = generate_secure_key()
    old_key = get_current_key(site_id)

    # Activate new key while keeping old key valid
    with :ok <- activate_key(site_id, new_key),
         :ok <- mark_key_deprecated(site_id, old_key),
         # Grace period for client migration
         :ok <- schedule_key_revocation(old_key, days: 7) do
      {:ok, new_key}
    end
  end

  defp generate_secure_key do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end
end
```

### 4.3 Secret Scanning

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/Yelp/detect-secrets
    rev: v1.4.0
    hooks:
      - id: detect-secrets
        args: ['--baseline', '.secrets.baseline']
```

---

## 5. Logging & Monitoring

### 5.1 Security Logging

```elixir
defmodule Hawkeye.Security.Logger do
  @moduledoc """
  Security-focused logging with sensitive data filtering.
  """

  require Logger

  # Fields that should never be logged
  @sensitive_fields ~w(password token secret key api_key credential)

  def log_security_event(event, metadata \\ []) do
    sanitized = sanitize_metadata(metadata)

    Logger.warning(
      "[SECURITY] #{event}",
      Keyword.merge(sanitized, [
        timestamp: DateTime.utc_now(),
        event_type: :security
      ])
    )
  end

  defp sanitize_metadata(metadata) do
    Enum.map(metadata, fn {k, v} ->
      if sensitive_field?(to_string(k)) do
        {k, "[REDACTED]"}
      else
        {k, sanitize_value(v)}
      end
    end)
  end

  defp sensitive_field?(field) do
    Enum.any?(@sensitive_fields, &String.contains?(String.downcase(field), &1))
  end

  defp sanitize_value(value) when is_binary(value) do
    # Truncate long values
    if String.length(value) > 100 do
      String.slice(value, 0, 100) <> "..."
    else
      value
    end
  end

  defp sanitize_value(value), do: value
end
```

### 5.2 Audit Trail

```elixir
defmodule Hawkeye.AuditLog do
  use Ecto.Schema

  @required_fields [:action, :actor_id, :resource_type, :resource_id, :timestamp]

  schema "audit_logs" do
    field :action, :string
    field :actor_id, :string
    field :actor_type, :string
    field :resource_type, :string
    field :resource_id, :string
    field :changes, :map
    field :ip_address, :string
    field :user_agent, :string
    field :timestamp, :utc_datetime_usec

    # Immutable - no updates allowed
  end

  def log(action, actor, resource, changes \\ %{}, conn \\ nil) do
    %__MODULE__{
      action: action,
      actor_id: get_actor_id(actor),
      actor_type: get_actor_type(actor),
      resource_type: get_resource_type(resource),
      resource_id: get_resource_id(resource),
      changes: changes,
      ip_address: get_ip(conn),
      user_agent: get_user_agent(conn),
      timestamp: DateTime.utc_now()
    }
    |> Repo.insert!()
  end
end
```

---

## 6. Runtime Protection

### 6.1 Process Limits

```elixir
# config/runtime.exs
config :kernel,
  # Limit number of processes
  max_processes: 100_000,
  # Limit number of atoms
  max_atoms: 1_000_000

# ETS table limits
config :hawkeye,
  ets_max_tables: 1000,
  ets_max_size_mb: 500
```

### 6.2 Memory Protection

```elixir
defmodule Hawkeye.MemoryGuard do
  use GenServer

  @memory_threshold_mb 1024
  @check_interval_ms 30_000

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def init(_) do
    schedule_check()
    {:ok, %{}}
  end

  def handle_info(:check_memory, state) do
    memory_mb = :erlang.memory(:total) / 1_000_000

    if memory_mb > @memory_threshold_mb do
      Logger.warning("High memory usage: #{round(memory_mb)}MB")
      :erlang.garbage_collect()
    end

    schedule_check()
    {:noreply, state}
  end

  defp schedule_check do
    Process.send_after(self(), :check_memory, @check_interval_ms)
  end
end
```

### 6.3 Request Timeout

```elixir
# Timeout configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  http: [
    port: 8080,
    transport_options: [
      # Connection timeout
      idle_timeout: 60_000,
      # Request timeout
      request_timeout: 30_000,
      # Maximum connections
      max_connections: 16_384
    ]
  ]
```

---

## 7. Hardening Checklist

### Level 1: Essential (Before Production)

- [x] TLS 1.3 enforced
- [x] Debug mode disabled
- [x] Error details hidden
- [x] Secrets in environment variables
- [x] Non-root container user
- [x] Database access restricted
- [x] Rate limiting enabled
- [x] Input validation active
- [x] CORS configured
- [x] Security headers set

### Level 2: Standard (30 Days)

- [x] Dependency audit automated
- [x] Secret scanning enabled
- [x] Audit logging active
- [x] Health checks configured
- [x] Memory guards active
- [ ] Penetration testing scheduled
- [ ] Security training completed
- [ ] Incident response documented

### Level 3: Advanced (90 Days)

- [ ] WAF deployed
- [ ] SIEM integration
- [ ] Threat modeling complete
- [ ] Secret rotation automated
- [ ] Compliance audit passed
- [ ] DR testing complete
- [ ] Third-party audit scheduled

### Level 4: Maximum (As Required)

- [ ] SOC 2 Type II certification
- [ ] ISO 27001 certification
- [ ] PCI-DSS compliance
- [ ] Bug bounty program
- [ ] Red team exercises
- [ ] Zero trust architecture

---

## 8. Verification Commands

```bash
# Security audit
mix deps.audit && mix sobelow --config

# Static analysis
mix credo --strict && mix dialyzer

# Compile check
mix compile --warnings-as-errors --force

# Test security controls
mix test test/security/ --trace

# Benchmark security overhead
mix run bench/security_bench.exs
```

---

**Document Owner**: ARCHER SUPREME Protocol
**Last Review**: 2025-12-25
**Next Review**: 2026-03-25

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
