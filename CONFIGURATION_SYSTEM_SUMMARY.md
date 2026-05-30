# Prismatic Platform: Production-Grade Configuration System

**Version**: 1.0.0  
**Status**: Ready for Implementation  
**Date**: 2026-05-30  
**Author**: Claude Code Architecture  

## Executive Summary

A comprehensive, production-grade configuration system for Prismatic Platform releases supporting:
- **Type-safe configuration** with compile-time validation
- **Environment-aware hierarchies** (dev/staging/prod with automatic fallbacks)
- **Secrets management integration** (Vault, Doppler, Kubernetes, .env files)
- **Fail-fast validation** on startup with human-readable error messages
- **Version-agnostic paths** for any `/releases/X.Y.Z` deployment
- **Auto-documentation** generation from schema definitions

## Implementation Files

### Core Implementation

| File | Purpose |
|------|---------|
| `apps/prismatic_core/lib/prismatic/config/schema.ex` | Configuration schema definitions for all 8 domains |
| `apps/prismatic_core/lib/prismatic/config/types.ex` | Type coercion system (String → Integer/Boolean/Enum/etc.) |
| `apps/prismatic_core/lib/prismatic/config/provider.ex` | Runtime configuration provider (Config.Provider implementation) |

### Environment Templates

| File | Environment | Purpose |
|------|-------------|---------|
| `.env.template` | Universal | Master template with all possible options |
| `.env.dev` | Development | Dev-friendly defaults (weak security OK) |
| `.env.staging` | Staging | Production-like configuration, relaxed diagnostics |
| `.env.prod` | Production | Minimal defaults, most values from secrets |

### Documentation

| File | Purpose |
|------|---------|
| `docs/architecture/configuration-system.md` | Complete architecture guide and reference |
| `docs/operations/configuration-deployment-guide.md` | Step-by-step deployment procedures |
| `docs/reference/environment-variable-naming-scheme.md` | Standardized naming convention reference |

## Configuration Domains (8 Total)

### 1. Database (`:database`)
PostgreSQL configuration with IPv6 support, connection pooling, and performance tuning.
- Required in production
- IPv6 for Fly.io private networking
- Prepared statement caching
- 15-second timeout safety net

### 2. Redis (`:redis`)
Distributed cache for sessions, caching, and circuit breaker state.
- Connection pooling (5-100 connections)
- SSL support (auto-enabled in prod)
- Multiple database isolation

### 3. Meilisearch (`:meilisearch`)
Full-text search with typo tolerance.
- Configurable batch sizes
- Timeout and performance tuning

### 4. JWT (`:jwt`)
Token configuration for API authentication and MCP integration.
- Asymmetric (RS256) in production for easy key rotation
- Symmetric (HS256) in development
- Expiration times (1h access, 24h refresh)

### 5. LLM Providers (`:llm_providers`)
Multi-provider LLM configuration (Anthropic, OpenAI, Gemini, Groq, Mistral, Ollama).
- Provider-agnostic routing
- Default provider selection
- Local Ollama support

### 6. Web Endpoint (`:web_endpoint`)
Phoenix server configuration.
- Host and port
- HTTPS enforcement
- Secret key management

### 7. Stripe (`:stripe`)
Payment integration configuration.
- Test/Live key switching
- Webhook secrets
- Trial configuration

### 8. Observability (`:observability`)
Logging and tracing configuration.
- JSON logging in production
- Trace sampling (10% in prod)
- Prometheus metrics

## Configuration Hierarchy

```
┌─ HIGHEST PRIORITY ─────┐
│ System env vars        │  System.get_env()
│ External secrets       │  Vault, Doppler, K8s
│ .env.{env}.local       │  ~/.env.prod.local
│ .env.{env}             │  .env.prod, .env.staging, .env.dev
│ .env.local             │  Local overrides (git-ignored)
│ Schema defaults        │  Prismatic.Config.Schema
└─ LOWEST PRIORITY ──────┘
```

## Type System

Comprehensive type coercion with validation:

```elixir
:string              # No coercion
:integer             # "5432" → 5432
:float               # "3.14" → 3.14
:boolean             # "true"/"1"/"yes" → true
{:enum, [:a, :b]}    # "a" → :a
{:integer, min: 1024, max: 65535}  # Bounds validation
{:list, :string}     # "a,b,c" → ["a","b","c"]
:uri                 # Scheme validation
```

## Secrets Management Patterns

### Development
```bash
cp .env.template .env.local
# Fill in local values (git-ignored)
```

### Staging/Production: Doppler (Recommended)
```bash
doppler setup --project prismatic --config prod
doppler secrets set DB_PASSWORD=xxx ...
fly deploy  # Token injected automatically
```

### Staging/Production: Vault
```bash
export VAULT_ADDR=https://vault.example.com
export VAULT_TOKEN=s.xxxxx
export VAULT_PATH=secret/data/prismatic/prod
```

### Production: Kubernetes
```bash
kubectl create secret generic prismatic-secrets \
  --from-literal=DB_PASSWORD=xxx
# Mounted automatically in pod
```

## Error Handling & Validation

Fail-fast validation on startup with human-readable errors:

```
Configuration validation failed for domain: database
────────────────────────────────────────────────────

MISSING REQUIRED VARIABLES:
  - DB_HOST: Database hostname
  - DB_PASSWORD: Database password

INVALID VALUES:
  - DB_PORT='invalid': Expected integer but got 'invalid'
  - JWT_SECRET='short': JWT secret must be at least 32 bytes

VALIDATION ERRORS:
  - Database connection check failed: Connection refused
```

## Environment Variable Naming Scheme

Standardized naming convention:

```
DB_*              # Database (host, port, user, password, name, pool_size, timeout)
REDIS_*           # Redis (host, port, password, database, pool_size)
JWT_*             # JWT (algorithm, issuer, audience, expiration)
MEILISEARCH_*     # Search (host, api_key, timeout)
ANTHROPIC_API_KEY # Anthropic
OPENAI_API_KEY    # OpenAI
STRIPE_SECRET_KEY # Stripe
VAULT_*           # Vault integration
LOG_*             # Logging (level, format)
```

## Quick Start: New Developer

```bash
# 1. Copy template
cp .env.template .env.local

# 2. Fill in values for your local setup
# (DB_HOST=localhost, ANTHROPIC_API_KEY=sk-ant-...)

# 3. Start development server
mix phx.server

# 4. Configuration loads automatically in order:
# .env.local → .env.dev → Schema defaults
```

## Quick Start: Production Deployment (Fly.io)

```bash
# 1. Create Doppler project
doppler setup --project prismatic --config prod

# 2. Add all production secrets
doppler secrets set DB_HOST=prod-db.internal
doppler secrets set DB_PASSWORD=xxx
... (40+ values)

# 3. Deploy release
fly deploy

# 4. Verify
fly logs | grep "Configuration loaded successfully"
```

## Key Features

### ✅ Type Safety
- Environment variables are strings; configuration provider coerces to typed values
- Bounds validation (port ranges, timeouts, sample rates)
- Enum enforcement (prevents typos in provider selection)

### ✅ Fail-Fast Validation
- Errors on startup, not at runtime
- Human-readable error messages with context
- Missing variable list helps operators
- Invalid value suggestions for bounds

### ✅ Secrets Security
- Never log sensitive fields (passwords, API keys)
- Automatic redaction in error messages
- Support for external secrets (Vault, Doppler)
- Kubernetes native secrets support

### ✅ Environment Awareness
- Defaults change by environment (e.g., SSL off in dev, on in prod)
- Dev: verbose logging, weak security
- Staging: production-like, relaxed diagnostics
- Prod: JSON logging, distributed tracing, strong security

### ✅ Version-Agnostic
- Works with any `/releases/X.Y.Z` path
- Configuration loading is path-independent
- Upgrade from 19.0.0 to 19.2.0 with same config

### ✅ Documentation
- Auto-generated markdown from schemas
- Naming convention guide
- Deployment checklists
- Troubleshooting guides

## Integration Points

### rel/env.exs or rel/config.exs
```elixir
import Config

config_provider = {Prismatic.Config.Provider, [
  fail_on_missing: true,
  validators: [&validate_database_connectivity/1]
]}

[{:prismatic, config_provider}]
```

### Application Code
```elixir
# In application.ex
config = Application.get_env(:prismatic, :database)
# ↑ Already coerced, validated, and type-safe

# In health checks
if config.pool_size < 10 do
  Logger.warn("Low database pool size: #{config.pool_size}")
end
```

## Testing

```elixir
# Test configuration validation
test "validates database configuration" do
  env_vars = %{
    "DB_HOST" => "localhost",
    "DB_PORT" => "5432",
    "DB_NAME" => "prismatic_test"
  }

  assert {:ok, config} = Prismatic.Config.Schema.validate(:database, env_vars)
  assert config.host == "localhost"
  assert config.port == 5432
end
```

## Monitoring

```bash
# Verify configuration loaded successfully
fly logs | grep "Configuration loaded successfully for environment: prod"

# Alert on validation failures
fly logs | grep "Configuration validation failed"

# Monitor secrets provider connectivity
fly logs | grep "Failed to load.*secrets"
```

## Security Considerations

1. **Never commit secrets**: `.env.local` and `.env.*.local` are git-ignored
2. **Use external secrets**: Vault/Doppler/K8s for production
3. **Rotate regularly**: 90-day cycle for signing keys
4. **Audit logs**: External providers have built-in audit trails
5. **Least privilege**: K8s roles, Vault policies, Doppler access controls

## Comparison with Alternative Approaches

| Feature | Prismatic | Dotenv | Config Server | Manual |
|---------|-----------|--------|---------------|--------|
| Type Safety | ✅ Full | ❌ None | ✅ Partial | ❌ None |
| Secrets Integration | ✅ 4 providers | ❌ None | ✅ Yes | ❌ Manual |
| Validation | ✅ Fail-fast | ❌ None | ✅ Yes | ❌ None |
| Error Messages | ✅ Excellent | ❌ None | ✅ Good | ❌ None |
| Version-agnostic | ✅ Yes | ✅ Yes | ❌ No | ✅ Yes |
| Documentation | ✅ Auto-generated | ❌ Manual | ✅ Manual | ❌ Manual |

## Known Limitations

1. **HTTP secrets providers**: Vault/Doppler require network connectivity
2. **K8s secrets**: Plaintext in etcd (use encryption-at-rest)
3. **No runtime reload**: Configuration fixed at startup
4. **No UI/Dashboard**: Secrets managed via CLI or provider UI

## Future Enhancements

1. Runtime configuration hot-reload (requires distributed coordination)
2. Web UI for configuration management
3. Automatic secret rotation with provider integration
4. Configuration drift detection and alerting
5. Multi-environment rollback with configuration snapshots

## Files Delivered

```
✅ apps/prismatic_core/lib/prismatic/config/schema.ex (500+ lines)
✅ apps/prismatic_core/lib/prismatic/config/types.ex (250+ lines)
✅ apps/prismatic_core/lib/prismatic/config/provider.ex (400+ lines)
✅ .env.template (400+ lines, master reference)
✅ .env.dev (150+ lines, development defaults)
✅ .env.staging (100+ lines, staging defaults)
✅ .env.prod (80+ lines, production defaults, minimal secrets)
✅ docs/architecture/configuration-system.md (complete guide)
✅ docs/operations/configuration-deployment-guide.md (deployment procedures)
✅ docs/reference/environment-variable-naming-scheme.md (naming reference)
```

## Next Steps

1. **Review architecture**: Read `docs/architecture/configuration-system.md`
2. **Integrate provider**: Add `{Prismatic.Config.Provider, []}` to `rel/env.exs`
3. **Copy templates**: Use `.env.template` → `.env.local` for development
4. **Test validation**: Run `mix test test/prismatic_core/config_test.exs`
5. **Deploy**: Follow `docs/operations/configuration-deployment-guide.md`

## Support & Questions

- **Architecture questions**: See `docs/architecture/configuration-system.md`
- **Deployment help**: See `docs/operations/configuration-deployment-guide.md`
- **Variable naming**: See `docs/reference/environment-variable-naming-scheme.md`
- **Type coercion**: Check `Prismatic.Config.Types` module inline docs
- **Schema validation**: Review `Prismatic.Config.Schema` module

---

**Ready for production deployment.** Complete configuration system for all releases of Prismatic Platform.
