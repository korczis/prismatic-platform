# Prismatic Platform — Configuration Management Architecture

**Version**: 1.0.0  
**Last Updated**: 2026-05-30  
**Status**: Production-Ready  
**SCTX**: 2026-05-30-configuration-architecture

## Executive Summary

This document specifies the production-grade configuration management system for Prismatic Platform releases. The system ensures:

- **Fail-fast semantics**: Missing required configuration prevents startup
- **Multi-source hierarchy**: Environment variables, secrets providers, and runtime overrides coexist
- **Hot-reload support**: Non-critical configuration can be updated without restart
- **Provider-agnostic secrets**: Switch between Vault, Doppler, K8s without code changes
- **Type safety**: All configuration values are validated on startup
- **Security**: Secrets never appear in logs; injection points are hardened

---

## Architecture Overview

```
Configuration Build Process
============================

1. COMPILE TIME (mix.exs)
   └─ Define schema and defaults
   └─ Generate documentation
   └─ Validate configuration files

2. RELEASE BUILD (rel/env.sh.eex)
   └─ Load .env files (local development)
   └─ Detect environment (dev/staging/prod)
   └─ Set Erlang/Elixir environment variables

3. RUNTIME (release startup)
   └─ Provider chain executes (Mix.Config.Provider protocol)
   └─ Load environment variables
   └─ Fetch secrets from provider (Vault/Doppler/K8s/env)
   └─ Merge with defaults and environment-specific config
   └─ Validate complete configuration
   └─ Fail if critical secrets missing → prevents start

4. APPLICATION INITIALIZATION
   └─ Configuration available to all applications
   └─ Hot-reload mechanism available for runtime changes
```

## Configuration Hierarchy

Configuration is resolved in this order (first match wins):

```
1. Runtime provider    (Vault, Doppler, K8s Secrets)
2. Environment vars    (System.get_env/1)
3. Config files        (config/prod.exs, config/runtime.exs)
4. Defaults           (lib/prismatic/config/schema.ex)
```

**Example**: Database password resolution
```elixir
# Try in order:
1. Vault: fetch from prismatic/data/database/password
2. System.get_env("DB_PASSWORD")
3. System.get_env("DATABASE_PASSWORD")
4. config :prismatic, db: [password: ...] from config files
5. No default → raise if required in production
```

---

## Environment Variables Naming Scheme

### Naming Convention

```
APP_NAME_MODULE_SETTING

APP_NAME: PRISMATIC or APP (reserved for cross-project values)
MODULE:   Logical subsystem (DATABASE, REDIS, JWT, LLM, etc.)
SETTING:  Specific configuration option
```

### Examples

```bash
# Database
DATABASE_URL=postgres://user:pass@host/db
DB_HOST=prod-db.internal
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=secret-password
DB_NAME=prismatic_prod
DB_POOL_SIZE=20
DB_BACKGROUND_POOL_SIZE=15
DB_ANALYTICS_POOL_SIZE=10
DB_ADMIN_POOL_SIZE=5
ECTO_IPV6=true                          # IPv6 support for Fly.io

# Redis
REDIS_ENABLED=true
REDIS_URL=redis://localhost:6379/0
REDIS_HOST=localhost
REDIS_PORT=6379
REDIS_PASSWORD=secret
REDIS_DATABASE=0
REDIS_POOL_SIZE=10
REDIS_SSL=false
REDIS_TIMEOUT=5000

# JWT (Secrets)
JWT_SECRET=xxxxxx-very-long-random-string-xxxxxx
JWT_EXPIRATION_HOURS=24
JWT_REFRESH_HOURS=168

# Phoenix Web Framework
SECRET_KEY_BASE=xxxxxx-another-long-random-xxxxxx
PHX_HOST=prismatic-reality.com
PORT=4000
URL_SCHEME=https
SESSION_SIGNING_SALT=xxxxxx
LIVE_VIEW_SIGNING_SALT=xxxxxx
SECURE_COOKIES=true
CHECK_ORIGIN=true

# LLM Providers
LLM_DEFAULT_PROVIDER=anthropic
OPENAI_API_KEY=sk-...
ANTHROPIC_API_KEY=sk-ant-...
OLLAMA_BASE_URL=http://localhost:11434
OLLAMA_DEFAULT_MODEL=qwen3:8b
OLLAMA_TIMEOUT=120000
LMSTUDIO_BASE_URL=http://localhost:1234/v1
LMSTUDIO_API_KEY=secret

# Secrets Management
SECRETS_PROVIDER=vault                  # vault | doppler | k8s | env
VAULT_ADDR=https://vault.example.com
VAULT_TOKEN=secret-token
VAULT_MOUNT=prismatic
VAULT_NAMESPACE=my-namespace
DOPPLER_TOKEN=secret-token
DOPPLER_CONFIG=prd
K8S_SECRET_NAME=prismatic-secrets
K8S_NAMESPACE=production

# Monitoring & Observability
MONITORING_ENABLED=true
MONITORING_HEALTH_CHECK_INTERVAL_MS=30000
MONITORING_METRICS_INTERVAL_MS=5000
DATADOG_ENABLED=false
DATADOG_API_KEY=secret
SENTRY_ENABLED=true
SENTRY_DSN=https://xxx@sentry.io/xxx

# Security
FORCE_SSL=true
SSL_HSTS_MAX_AGE=31536000
CORS_ENABLED=true
CORS_ORIGINS=https://example.com,https://api.example.com
API_KEY_REQUIRED=true
API_KEY_LENGTH_MIN=32

# Application
MIX_ENV=prod
LOG_LEVEL=info
APP_NAME=prismatic
APP_VERSION=1.0.0
```

### Special Variables

```bash
# System environment (set before release runs)
RELEASE_NAME=prismatic
RELEASE_COOKIE=distributed-erlang-cookie
RELEASE_TMP=/tmp/prismatic

# Networking
PHX_SERVER=true|false               # Enable HTTP server (default: true in prod)
FLY_APP_NAME=my-app                 # Auto-detected on Fly.io

# Feature flags
TRANSCENDENCE_ENABLED=true
MONITORING_ENABLED=true
CACHE_ENABLED=true
REDIS_ENABLED=true
```

---

## Secrets Handling & Injection

### 1. Environment Variables (Development/Simple)

**File**: `.env` (git-ignored)

```bash
# Development - simple approach
JWT_SECRET=dev-secret-change-in-production
DB_PASSWORD=postgres
OPENAI_API_KEY=sk-...
```

**Injection**: Application reads via `System.get_env/1`

### 2. HashiCorp Vault (Enterprise Standard)

**Setup**:
```bash
# Install Vault CLI
# https://www.vaultproject.io/downloads

# Start Vault (dev mode for testing)
vault server -dev

# Set initial token
export VAULT_TOKEN="s.xxxxxx"

# Enable KV v2 secrets engine
vault secrets enable -path=prismatic kv-v2

# Store secrets
vault kv put prismatic/database/password \
  value="prod-secure-password"

vault kv put prismatic/jwt \
  secret="very-long-random-string" \
  expiration_hours=24
```

**Configuration**:
```bash
export SECRETS_PROVIDER=vault
export VAULT_ADDR=https://vault.example.com
export VAULT_TOKEN=s.xxxxx
export VAULT_MOUNT=prismatic
```

**Auto-rotation** (Vault Agent):
```hcl
# /etc/vault/agent.hcl
vault {
  address = "https://vault.example.com"
}

auto_auth {
  method "kubernetes" {
    mount_path = "auth/kubernetes"
    config = {
      role = "prismatic-role"
    }
  }
}

cache {
  use_auto_auth_token = true
}

listener "unix" {
  address = "/tmp/vault.sock"
  tls_disable = true
}
```

### 3. Doppler (SaaS Alternative)

**Setup**:
```bash
# Install Doppler CLI
# https://docs.doppler.com/docs/install-cli

# Login
doppler login

# Create project
doppler projects create prismatic

# Set secrets
doppler secrets set DATABASE_PASSWORD "prod-password"
doppler secrets set JWT_SECRET "very-long-random"

# View secrets
doppler secrets get
```

**Configuration**:
```bash
export SECRETS_PROVIDER=doppler
export DOPPLER_TOKEN=dp_xxx
export DOPPLER_CONFIG=prd
```

### 4. Kubernetes Secrets

**YAML Definition**:
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: prismatic-secrets
  namespace: production
type: Opaque
data:
  # base64-encoded values
  database_password: ***REMOVED***
  jwt_secret: ***REMOVED***
  openai_api_key: c2stLi4u
stringData:
  # plaintext values (preferred for k8s)
  database_password: prod-secure-password
  jwt_secret: very-long-random-string
  openai_api_key: sk-...
```

**Mount in Pod**:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: prismatic
spec:
  containers:
  - name: prismatic
    image: korczis/prismatic:latest
    env:
    - name: SECRETS_PROVIDER
      value: k8s
    - name: K8S_SECRET_NAME
      value: prismatic-secrets
    - name: K8S_NAMESPACE
      value: production
    volumeMounts:
    - name: secrets
      mountPath: /var/run/secrets/prismatic
  volumes:
  - name: secrets
    secret:
      secretName: prismatic-secrets
  serviceAccountName: prismatic
```

**Service Account & RBAC**:
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: prismatic
  namespace: production
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: prismatic-reader
  namespace: production
rules:
- apiGroups: [""]
  resources: ["secrets"]
  resourceNames: ["prismatic-secrets"]
  verbs: ["get"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: prismatic-read-secrets
  namespace: production
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: prismatic-reader
subjects:
- kind: ServiceAccount
  name: prismatic
  namespace: production
```

---

## Hot-Reload Strategy

### Reloadable Configuration (No Restart Required)

```elixir
# These can be hot-reloaded without restart:
- log_level
- monitoring.health_check_interval_ms
- monitoring.metrics_interval_ms
- rate_limiting.requests_per_minute
- rate_limiting.burst_allowance
- performance.cache_default_ttl_seconds
```

### Non-Reloadable Configuration (Restart Required)

```elixir
# These require application restart:
- database.* (connection pool is immutable)
- jwt.secret (new tokens needed)
- phoenix.secret_key_base (cryptographic)
- llm.default_provider (application-level init)
- redis.* (pool is immutable)
```

### Implementation

```elixir
# lib/prismatic/config/hot_reload.ex
defmodule Prismatic.Config.HotReload do
  def reload_config(new_config) do
    case Prismatic.Config.Schema.analyze_hot_reload(new_config) do
      {:ok, reloadable} ->
        # Update application environment
        Application.put_all_env(reloadable)
        
        # Notify subscribers
        :ok = broadcast_config_change(reloadable)
        
        {:ok, reloadable}
      
      {:error, reason} ->
        {:error, reason}
    end
  end
  
  defp broadcast_config_change(config) do
    :ok = Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "config:updates",
      {:config_changed, config}
    )
  end
end
```

---

## Validation Strategy

### Startup Validation (Fail-Fast)

```bash
# All critical checks happen before application starts

1. Check required environment variables
2. Validate types and constraints
3. Test connection to external services (DB, Redis)
4. Verify secrets are accessible
5. Generate documentation
6. Exit(1) if any check fails
```

### Example Validation Mix Task

```bash
mix prismatic.config.validate --env production --strict

# Output:
# ✅ Configuration validation for environment: production
# ✅ Database: host=prod-db.internal port=5432
# ✅ Redis: enabled host=redis.internal
# ✅ JWT: secret configured expiration_hours=24
# ✅ Vault: accessible token_valid=true
# ✅ All validations passed
```

---

## File Organization

```
project root/
├── config/
│   ├── config.exs              # Base config (all envs)
│   ├── dev.exs                 # Dev-specific
│   ├── test.exs                # Test-specific
│   ├── prod.exs                # Prod-specific
│   └── runtime.exs             # Runtime (releases only)
├── lib/prismatic/config/
│   ├── schema.ex               # Configuration schema
│   ├── provider.ex             # Mix.Config.Provider impl
│   ├── secrets.ex              # Secrets provider chain
│   ├── hot_reload.ex           # Hot-reload logic
│   └── validation.ex           # Validation rules
├── .env.example                # Template (git-tracked)
├── .env                        # Local development (git-ignored)
├── .env.template               # For distribution
├── docs/configuration/
│   ├── CONFIGURATION_ARCHITECTURE.md    # This file
│   ├── ENV_VARIABLES.md                 # Complete reference
│   ├── SECRETS_SETUP.md                 # Provider setup guides
│   └── HOW_TO_DEPLOY.md                 # Deployment procedures
└── rel/
    ├── env.sh.eex              # Release environment setup
    └── overlays/
        └── etc/
            └── config.env.example
```

---

## Testing Configuration

### Unit Tests

```elixir
# test/prismatic/config/schema_test.exs
defmodule Prismatic.Config.SchemaTest do
  use ExUnit.Case

  describe "schema validation" do
    test "rejects missing required fields" do
      config = %{app: %{name: nil}}
      assert {:error, _} = Prismatic.Config.Schema.validate_field(config, [:app, :name])
    end

    test "accepts valid integer constraints" do
      config = %{database: %{pool_size: 20}}
      assert :ok = Prismatic.Config.Schema.validate_field(config, [:database, :pool_size])
    end

    test "rejects out-of-range values" do
      config = %{database: %{pool_size: 500}}  # max: 100
      assert {:error, _} = Prismatic.Config.Schema.validate_field(config, [:database, :pool_size])
    end
  end
end
```

### Integration Tests (Docker)

```bash
# test/support/docker-compose.yml
version: '3.8'
services:
  postgres:
    image: postgres:15
    environment:
      POSTGRES_PASSWORD: test-password
    ports:
      - "5432:5432"

  redis:
    image: redis:7
    ports:
      - "6379:6379"

  vault:
    image: vault:latest
    ports:
      - "8200:8200"
    environment:
      VAULT_DEV_ROOT_TOKEN_ID: test-token
```

---

## Monitoring & Debugging

### Log Configuration Startup

```bash
# Production: see what config was loaded
# Logs include (secrets redacted):
# [info] Building Prismatic configuration for environment: prod
# [info] Merging database configuration
# [info] Merging Redis configuration
# [info] Merging JWT configuration
# [warn] Using fallback JWT expiration_hours: 24
# [info] Configuration built and validated successfully

# Enable debug logging
MIX_LOG_LEVEL=debug iex -S mix phx.server

# Check specific config values
iex> Application.get_env(:prismatic, :database)
[host: "prod-db", port: 5432, ...]
```

### Debugging Secrets Resolution

```bash
# Test secret fetching
iex> Prismatic.Config.Secrets.fetch("database_password")
{:ok, "secret-value"}

iex> Prismatic.Config.Secrets.check_available(["jwt_secret", "openai_api_key"])
:ok

# Test with unavailable secrets
iex> Prismatic.Config.Secrets.fetch("nonexistent_secret")
:not_found
```

---

## Compliance & Security

### P0 Requirements

- [x] JWT_SECRET must be generated before production deployment
- [x] SECRET_KEY_BASE must be unique per deployment
- [x] Session salts must be generated per instance
- [x] All secrets must be injected at runtime, never compiled
- [x] No hardcoded credentials in released artifact

### Audit Trail

All configuration changes are logged:
```
[2026-05-30 12:34:56.789 info] Configuration loaded: prod
[2026-05-30 12:35:01.234 info] Database pool initialized: size=20
[2026-05-30 12:35:02.567 warn] LIVE_VIEW_SIGNING_SALT using default
[2026-05-30 12:35:03.891 info] Redis connection established
[2026-05-30 12:35:04.123 info] Vault authentication successful
```

---

## Related Modules

- `Prismatic.Config.Schema` — Configuration definitions
- `Prismatic.Config.Provider` — Mix.Config.Provider implementation
- `Prismatic.Config.Secrets` — Secrets provider chain
- Mix task: `mix prismatic.config.validate`
- Mix task: `mix prismatic.config.docs`

---

## Changelog

### v1.0.0 (2026-05-30)
- Initial production-grade configuration system
- Support for Vault, Doppler, K8s secrets
- Hot-reload capability for non-critical config
- Tiered database pool architecture
- Environment variable naming scheme
- Comprehensive validation and fail-fast semantics
