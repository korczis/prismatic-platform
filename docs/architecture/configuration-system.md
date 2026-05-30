# Production-Grade Configuration System for Prismatic Platform

## Overview

Prismatic implements a multi-layered, production-grade configuration system that provides:

- **Type-safe configuration** with runtime coercion and validation
- **Environment-aware hierarchies** (defaults → dev/staging/prod overrides → secrets)
- **Fail-fast validation** on startup with human-readable error messages
- **Secrets management** integration (Vault, Doppler, Kubernetes, .env files)
- **Version-agnostic paths** supporting any `/releases/X.Y.Z` deployment structure
- **Auto-documentation generation** from schema definitions
- **Sensitive field redaction** in logs and error messages

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                  Prismatic Configuration                    │
├─────────────────────────────────────────────────────────────┤
│  APPLICATION STARTUP (rel/env.exs or rel/config.exs)        │
│                       ↓                                      │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Prismatic.Config.Provider (Config.Provider impl)  │    │
│  │  ✓ Runtime initialization                          │    │
│  │  ✓ Multi-source collection                         │    │
│  │  ✓ Validation with fail-fast                       │    │
│  └─────────────────────────────────────────────────────┘    │
│         ↓         ↓         ↓         ↓         ↓           │
│      .env.   .env.{env}  System    Secrets    Runtime      │
│      local   (.prod/.staging/.dev)  Envs      Callbacks    │
│      ↓         ↓         ↓         ↓         ↓             │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Prismatic.Config.Schema (validation)              │    │
│  │  ✓ Type definitions                                │    │
│  │  ✓ Required/optional enforcement                  │    │
│  │  ✓ Custom validators                              │    │
│  └─────────────────────────────────────────────────────┘    │
│         ↓                                                    │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Prismatic.Config.Types (coercion)                 │    │
│  │  ✓ String → Atom, Integer, Float, Boolean, etc.    │    │
│  │  ✓ Bounds validation                               │    │
│  │  ✓ Enum enforcement                                │    │
│  └─────────────────────────────────────────────────────┘    │
│         ↓                                                    │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Application Configuration (config)                │    │
│  │  :prismatic, :prismatic_web, etc.                 │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
```

## Configuration Hierarchy

Configuration is loaded in this priority order (highest wins):

1. **System environment variables** (always highest priority, `System.get_env()`)
2. **External secrets providers** (Vault, Doppler, Kubernetes)
3. **Environment-specific files** (`.env.prod`, `.env.staging`, `.env.dev`)
4. **Local overrides** (`.env.local`, `.env.{env}.local`)
5. **Defaults** (in `Prismatic.Config.Schema`)

### Example: `DB_PASSWORD`

```bash
# Production deployment on Kubernetes:
# 1. Check System.get_env("DB_PASSWORD") → found in K8s Secret
# 2. Use K8s Secret value

# Development with .env.local:
# 1. Check System.get_env("DB_PASSWORD") → not found
# 2. Check .env.local → found "postgres"
# 3. Use "postgres"

# Fallback (not recommended):
# 1. All sources checked → not found
# 2. Use default from schema (if defined)
```

## Environment-Specific Files

### .env.template
Master template with all possible configuration options and descriptions.

```bash
# Copy to .env.local for local development
cp .env.template .env.local
```

### .env.local
**Git-ignored** local overrides for your machine. Always loaded if present.

```bash
# .env.local (local development)
DB_HOST=localhost
ANTHROPIC_API_KEY=sk-ant-***REMOVED***
```

### .env.{environment}
Environment-specific defaults for dev/staging/prod.

```
.env.dev       → Development defaults (weak security OK)
.env.staging   → Staging defaults (production-like security)
.env.prod      → Production defaults (most values from secrets)
```

### .env.{environment}.local
Local overrides for specific environment. Rarely used (prefer .env.local).

## Configuration Domains

### 1. Database (`:database`)

**Schema location**: `Prismatic.Config.Schema.schema(:database, :prod)`

**Key fields**:
- `DB_HOST` / `DB_PORT` / `DB_USER` / `DB_PASSWORD` / `DB_NAME`
- `DB_POOL_SIZE` - Connection pooling (dev: 10, prod: 20)
- `DB_TIMEOUT` - Query timeout (dev: 5s, prod: 15s)
- `DB_STATEMENT_TIMEOUT` - PostgreSQL statement timeout
- `ECTO_IPV6` - Enable IPv6 for Fly.io private networking
- `DB_PREPARE` - Prepared statement mode (`:named` for caching)

**Type validation**:
```elixir
iex> Prismatic.Config.Schema.validate(:database, %{
...>   "DB_HOST" => "localhost",
...>   "DB_PORT" => "5432",
...>   "DB_NAME" => "prismatic_prod"
...> })
{:ok, %{host: "localhost", port: 5432, database: "prismatic_prod", ...}}
```

### 2. Redis (`:redis`)

**Key fields**:
- `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` / `REDIS_DATABASE`
- `REDIS_POOL_SIZE` - Connection pool (dev: 5, prod: 20)
- `REDIS_SSL` - Enable SSL (auto-true in prod)

### 3. Meilisearch (`:meilisearch`)

**Key fields**:
- `MEILISEARCH_HOST` - Search engine endpoint
- `MEILISEARCH_MASTER_KEY` - Admin API key (sensitive)
- `MEILISEARCH_BATCH_SIZE` - Indexing batch size

### 4. JWT (`:jwt`)

**Key fields**:
- `MCP_JWT_SECRET` - Token signing secret (min 32 bytes)
- `JWT_ALGORITHM` - `:hs256` (dev) or `:rs256` (prod)
- `JWT_ISSUER` - Token issuer identifier
- `JWT_EXPIRATION_HOURS` - Access token TTL

**Validation**:
```elixir
# Must be min 32 bytes for security
iex> Prismatic.Config.Types.coerce("short", :jwt_secret)
{:error, "JWT secret must be at least 32 bytes (5 provided)"}
```

### 5. LLM Providers (`:llm_providers`)

**Key fields**:
- `ANTHROPIC_API_KEY` - Claude API key
- `OPENAI_API_KEY` - GPT API key (optional)
- `GEMINI_API_KEY` - Gemini API key (optional)
- `GROQ_API_KEY` - Groq API key (optional)
- `MISTRAL_API_KEY` - Mistral API key (optional)
- `LLM_DEFAULT_PROVIDER` - Which provider to use by default

### 6. Web Endpoint (`:web_endpoint`)

**Key fields**:
- `PHX_HOST` - Hostname for URL generation
- `PORT` - HTTP server port
- `SECRET_KEY_BASE` - Phoenix secret (min 64 bytes)
- `URL_SCHEME` - `:http` or `:https`
- `FORCE_SSL` - Redirect HTTP to HTTPS

### 7. Stripe (`:stripe`)

**Key fields**:
- `STRIPE_SECRET_KEY` - API key (`sk_test_*` or `sk_live_*`)
- `STRIPE_PUBLIC_KEY` - Publishable key
- `STRIPE_WEBHOOK_SECRET` - Webhook signing secret

**Validation**:
```elixir
iex> validate_stripe_key("sk_live_123")
:ok

iex> validate_stripe_key("invalid_key")
{:error, "Invalid Stripe key format (must start with sk_test_ or sk_live_)"}
```

### 8. Observability (`:observability`)

**Key fields**:
- `LOG_LEVEL` - `:debug` (dev) or `:info` (prod)
- `LOG_FORMAT` - `:text` (dev) or `:json` (prod)
- `TELEMETRY_ENABLED` - Enable metrics collection
- `TRACE_SAMPLE_RATE` - Distributed tracing sample rate (0.0-1.0)

## Type Coercion System

All configuration values come as strings from environment variables. The `Prismatic.Config.Types` module coerces them to typed values:

### Supported Types

```elixir
:string              # No coercion
:binary              # UTF-8 string to binary
:integer             # "5432" → 5432
:float               # "3.14" → 3.14
:boolean             # "true"/"yes"/"1"/"on" → true
:atom                # ❌ FORBIDDEN (unbounded)
{:enum, [:a, :b]}    # "a" → :a
{:integer, min: 1, max: 65535}   # Bounds validation
{:float, min: 0.0, max: 1.0}     # Range validation
{:list, :string}     # "a,b,c" or ["a","b","c"]
{:map, :string, :integer}  # JSON map
:uri                 # URI with scheme validation
```

### Examples

```elixir
iex> Prismatic.Config.Types.coerce("true", :boolean)
{:ok, true}

iex> Prismatic.Config.Types.coerce("5432", :integer)
{:ok, 5432}

iex> Prismatic.Config.Types.coerce("5432", {:integer, min: 1024, max: 65535})
{:ok, 5432}

iex> Prismatic.Config.Types.coerce("prod", {:enum, [:dev, :staging, :prod]})
{:ok, :prod}

iex> Prismatic.Config.Types.coerce("a,b,c", {:list, :string})
{:ok, ["a", "b", "c"]}

iex> Prismatic.Config.Types.coerce("invalid", {:integer, min: 1, max: 10})
{:error, "Expected integer but got 'invalid'"}
```

## Secrets Management Patterns

### Development: .env Files

```bash
# .env.local (git-ignored)
DB_HOST=localhost
DB_PASSWORD=postgres
ANTHROPIC_API_KEY=sk-ant-your-key
```

**Pros**: Simple, no external dependencies
**Cons**: Secrets in files, not suitable for production

### Staging/Production: Doppler (Recommended)

```bash
# Install Doppler CLI: https://www.doppler.com/docs/cli
doppler login

# Set up secrets for prod environment
doppler setup --project prismatic --config prod

# Sync to .env (optional)
doppler run -c prod -- env | grep -E "^[A-Z_]+" > /tmp/doppler.env
```

**Configuration**:
```bash
export DOPPLER_TOKEN=dp_prod_xxxxx
```

**Pros**: Managed secrets, audit logs, easy rotation, free tier available
**Cons**: External dependency

### Staging/Production: HashiCorp Vault

```bash
# Store secrets in Vault
vault kv put secret/prismatic/prod \
  DB_PASSWORD=secure_password \
  ANTHROPIC_API_KEY=sk-ant-xxx \
  STRIPE_SECRET_KEY=sk_live_xxx
```

**Configuration**:
```bash
export VAULT_ADDR=https://vault.example.com:8200
export VAULT_TOKEN=s.xxxxx  # or use K8s auth
export VAULT_PATH=secret/data/prismatic/prod
```

**Pros**: Enterprise-grade, self-hosted, strong audit
**Cons**: Operational complexity

### Production: Kubernetes Secrets (Native)

```bash
# Create secret in Kubernetes
kubectl create secret generic prismatic-secrets \
  --from-literal=DB_PASSWORD=secure_password \
  --from-literal=ANTHROPIC_API_KEY=sk-ant-xxx \
  -n prismatic

# Mount in Pod (deployment.yaml)
spec:
  containers:
  - name: prismatic
    envFrom:
    - secretRef:
        name: prismatic-secrets
```

**Pros**: Native K8s, no external dependencies, built-in rotation
**Cons**: K8s-only, plaintext in etcd (use encryption-at-rest)

### Production: AWS Secrets Manager

```bash
# Create secret
aws secretsmanager create-secret \
  --name prismatic/prod \
  --secret-string '{
    "DB_PASSWORD": "...",
    "ANTHROPIC_API_KEY": "..."
  }'

# Pod IAM role automatically loads via external secrets operator
# (requires External Secrets Operator: https://external-secrets.io/)
```

**Pros**: AWS-native, automatic rotation, audit logging
**Cons**: AWS-specific

## Validation and Error Handling

### Compile-Time Validation

Validation occurs at application startup in `Prismatic.Config.Provider.load_config/2`:

```elixir
# rel/env.exs or rel/config.exs
config_provider = {Prismatic.Config.Provider, [
  fail_on_missing: true,
  validators: [&validate_database_connectivity/1]
]}
```

### Example Error Output

```
Configuration validation failed for domain: database
────────────────────────────────────────────────────

MISSING REQUIRED VARIABLES:
  - DB_HOST: Database hostname (supports IPv6 on Fly.io private networking)
  - DB_NAME: Database name

INVALID VALUES:
  - DB_PORT='invalid': Expected integer but got 'invalid'
  - DB_TIMEOUT='500': Value 500 is less than minimum 1000

VALIDATION ERRORS:
  - Database connection check failed: Connection refused
```

### Custom Validators

```elixir
# Add custom validator to configuration provider
config_provider = {Prismatic.Config.Provider, [
  validators: [
    &validate_database_connectivity/1,
    &validate_redis_connectivity/1,
    &validate_api_keys/1
  ]
]}

# Define validators
defp validate_database_connectivity(config) do
  case Prismatic.Repo.query("SELECT 1") do
    {:ok, _} -> :ok
    {:error, reason} -> {:error, "Database connection failed: #{reason}"}
  end
end
```

## Version-Agnostic Release Paths

Configuration supports deployments from any release path:

```
/releases/19.0.0/
/releases/19.1.0/
/releases/19.2.0/
/releases/20.0.0/
... etc ...
```

All paths use the same configuration system via `System.get_env()` and `.env` files in the working directory.

## Configuration Documentation

Auto-generate schema documentation:

```elixir
iex> Prismatic.Config.Schema.generate_docs(:database)
"""
# DATABASE CONFIGURATION

PostgreSQL database configuration with connection pooling and performance tuning

## Environment Variables

### DB_HOST
...
"""
```

Generate all documentation:

```bash
mix config.docs > docs/configuration/environment-variables.md
```

## Implementation in rel/env.exs

```elixir
# rel/env.exs or rel/config.exs

import Config

# Configure the configuration provider
config_provider = {Prismatic.Config.Provider, [
  fail_on_missing: true,
  environment: System.get_env("MIX_ENV", "prod"),
  log_level: :info,
  validators: [
    # Add custom validators here
  ]
]}

# Return the configuration provider tuple
[{:prismatic, config_provider}]
```

## Testing Configuration

```elixir
defmodule Prismatic.ConfigTest do
  use ExUnit.Case

  describe "database configuration" do
    test "validates database configuration" do
      env_vars = %{
        "DB_HOST" => "localhost",
        "DB_PORT" => "5432",
        "DB_USER" => "postgres",
        "DB_PASSWORD" => "postgres",
        "DB_NAME" => "prismatic_test"
      }

      assert {:ok, config} = Prismatic.Config.Schema.validate(:database, env_vars)
      assert config.host == "localhost"
      assert config.port == 5432
    end

    test "fails on missing required variables" do
      env_vars = %{"DB_HOST" => "localhost"}

      assert {:error, %{missing: missing}} = Prismatic.Config.Schema.validate(:database, env_vars)
      assert "DB_PORT" in missing
      assert "DB_NAME" in missing
    end

    test "validates port bounds" do
      env_vars = %{
        "DB_HOST" => "localhost",
        "DB_PORT" => "99999"  # Invalid port
      }

      assert {:error, %{invalid: invalid}} = Prismatic.Config.Schema.validate(:database, env_vars)
      assert Map.has_key?(invalid, "DB_PORT")
    end
  end
end
```

## Monitoring and Observability

Configuration changes are logged:

```bash
# View startup configuration log
docker logs -f prismatic | grep "Configuration loaded"

# Check which config files were loaded
docker logs -f prismatic | grep "Loading config from"

# Validate production configuration
just validate-config prod
```

## Troubleshooting

### Issue: "Configuration validation failed for domain: database"

1. Check `.env.prod` exists and is readable
2. Verify external secrets provider is accessible (Vault, Doppler, K8s)
3. Confirm all required variables are set:
   ```bash
   grep "required: true" apps/prismatic_core/lib/prismatic/config/schema.ex
   ```

### Issue: "Expected integer but got 'invalid'"

Type coercion failed. Check environment variable format:
```bash
# ✓ Correct
export DB_PORT=5432

# ✗ Wrong
export DB_PORT="postgres"
```

### Issue: "Database connection refused"

Configuration is valid but runtime connectivity failed:
1. Verify database is running: `nc -zv db_host db_port`
2. Check credentials: `psql -h db_host -U db_user -d db_name`
3. Review PostgreSQL logs for errors

## Best Practices

### Development
- Use `.env.local` for all local overrides
- Never commit `.env.local` (it's git-ignored)
- Use `cp .env.template .env.local` to bootstrap

### Staging
- Load most configuration from external secrets (Vault, Doppler)
- Keep `.env.staging` for defaults only
- Use similar database/redis/meilisearch as production
- Enable full logging and tracing for troubleshooting

### Production
- **All secrets** from external provider (never in `.env.prod`)
- Use strong type validation and fail-fast on startup
- Enable JSON logging for aggregation
- Monitor configuration validation errors
- Rotate secrets regularly (provider-specific tools)

### Security
- Never log sensitive fields (passwords, API keys)
- Use `Prismatic.Config.Schema.sensitive_fields(:domain)` to redact
- Prefer external secrets over environment variables
- Use short-lived tokens (1 hour access, 24 hour refresh)
- Rotate signing keys every 90 days

## Related Documentation

- **[ZERO Pillar](../../.aiad/policies/zero-zero-error-runtime-operations.policy.md)** - Runtime error prevention
- **[Production Validation Doctrine](../../.aiad/policies/production-validation-doctrine.policy.md)** - Deployment pipelines
- **[Security Policies](../../.aiad/policies/)** - Secrets and SEAL pillar
