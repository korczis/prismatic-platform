# Configuration Quick Reference Card

**Print this and keep it on your desk during deployments.**

## Environment Variables by Category

### Database (PostgreSQL)
```
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=***              (sensitive)
DB_NAME=prismatic_prod
DB_POOL_SIZE=20             (dev: 10, prod: 20)
DB_TIMEOUT=15000            (dev: 5000, prod: 15000)
DB_STATEMENT_TIMEOUT=15000
ECTO_IPV6=false             (true for Fly.io)
DB_PREPARE=named
DB_STACKTRACE=false         (dev: true, prod: false)
DB_LOG=false                (dev: true, prod: false)
```

### Redis Cache
```
REDIS_HOST=localhost
REDIS_PORT=6379
REDIS_PASSWORD=***          (sensitive)
REDIS_DATABASE=0
REDIS_POOL_SIZE=10
REDIS_TIMEOUT=5000
REDIS_SSL=false             (dev: false, prod: true)
```

### Search (Meilisearch)
```
MEILISEARCH_HOST=http://localhost:7700
MEILISEARCH_MASTER_KEY=***  (sensitive)
MEILISEARCH_TIMEOUT=30000
MEILISEARCH_BATCH_SIZE=1000
```

### JWT & Security
```
MCP_JWT_SECRET=***          (sensitive, min 32 bytes)
SECRET_KEY_BASE=***         (sensitive, min 64 bytes)
JWT_ALGORITHM=hs256         (dev: hs256, prod: rs256)
JWT_ISSUER=prismatic-platform
JWT_AUDIENCE=mcp-api
JWT_EXPIRATION_HOURS=1
JWT_REFRESH_HOURS=24
LIVE_VIEW_SIGNING_SALT=phx_signing_salt
```

### Web Server (Phoenix)
```
PHX_HOST=localhost
PORT=4000
URL_SCHEME=http             (dev: http, prod: https)
FORCE_SSL=false             (dev: false, prod: true)
LOG_HTTP_REQUESTS=true      (dev: true, prod: false)
```

### LLM Providers
```
ANTHROPIC_API_KEY=sk-ant-*** (sensitive, required prod)
OPENAI_API_KEY=sk-***        (sensitive, optional)
GEMINI_API_KEY=***           (sensitive, optional)
GROQ_API_KEY=gsk_***         (sensitive, optional)
MISTRAL_API_KEY=***          (sensitive, optional)
OLLAMA_BASE_URL=http://localhost:11434
LLM_DEFAULT_PROVIDER=anthropic
```

### Payments (Stripe)
```
STRIPE_SECRET_KEY=sk_test_***  (sensitive)
STRIPE_PUBLIC_KEY=pk_test_***
STRIPE_WEBHOOK_SECRET=***      (sensitive)
STRIPE_TRIAL_DAYS=14
```

### Observability
```
LOG_LEVEL=debug             (dev: debug, prod: info)
LOG_FORMAT=text             (dev: text, prod: json)
TELEMETRY_ENABLED=true
PROMETHEUS_PORT=9568
TRACE_SAMPLE_RATE=1.0       (dev: 1.0, prod: 0.1)
```

### Secrets Providers
```
VAULT_ADDR=https://vault.example.com
VAULT_TOKEN=s.***           (sensitive)
VAULT_PATH=secret/data/prismatic/prod

DOPPLER_TOKEN=dp_***        (sensitive)

KUBERNETES_SERVICE_HOST=kubernetes.default.svc
  (set automatically by K8s)
```

## Type Validation Quick Reference

| Type | Example | Coerced To |
|------|---------|-----------|
| :string | "localhost" | "localhost" |
| :integer | "5432" | 5432 |
| :float | "0.1" | 0.1 |
| :boolean | "true" | true |
| :boolean | "1" | true |
| :boolean | "false" | false |
| :boolean | "0" | false |
| {:enum, [:dev, :prod]} | "prod" | :prod |
| {:integer, min: 1024, max: 65535} | "5432" | 5432 ✓ |
| {:integer, min: 1024, max: 65535} | "80" | ❌ Error |

## Configuration Loading Order

```
1. Defaults (in code)
   ↓
2. .env.local (if exists)
   ↓
3. .env.{MIX_ENV} (.env.dev, .env.prod, .env.staging)
   ↓
4. .env.{MIX_ENV}.local (if exists)
   ↓
5. External secrets (Vault, Doppler, K8s)
   ↓
6. System environment variables (HIGHEST PRIORITY)
   ↓
FINAL CONFIGURATION
```

## Common Deployment Scenarios

### Scenario 1: Local Development

```bash
# 1. Copy template
cp .env.template .env.local

# 2. Edit .env.local with local values
DB_HOST=localhost
DB_PASSWORD=postgres
ANTHROPIC_API_KEY=sk-ant-dev-key

# 3. Start server
mix phx.server
```

### Scenario 2: Fly.io Production

```bash
# 1. Create Doppler project and add secrets
doppler setup --project prismatic --config prod
doppler secrets set DB_PASSWORD=xxx ...

# 2. Deploy
fly deploy

# 3. Verify
fly logs | grep "Configuration loaded successfully"
```

### Scenario 3: Kubernetes Production

```bash
# 1. Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=DB_PASSWORD=xxx \
  -n prismatic

# 2. Deploy
kubectl apply -f deployment.yaml

# 3. Verify
kubectl logs -f pod/prismatic-xxx | grep "Configuration loaded successfully"
```

## Troubleshooting Matrix

| Symptom | Cause | Fix |
|---------|-------|-----|
| "Configuration validation failed" | Missing required vars | Check all DB_*, JWT_*, STRIPE_* variables |
| "Expected integer but got 'invalid'" | Type coercion failed | Use numeric values for _PORT, _SIZE, _TIMEOUT |
| "Database connection refused" | DB not running or wrong host | `nc -zv $DB_HOST $DB_PORT` |
| "Could not load Doppler secrets" | Token invalid or expired | `doppler run -c prod -- env` |
| "Pod won't start" | Secrets not mounted | `kubectl describe pod -n prismatic` |
| "Application crashes at startup" | Validation error | `fly logs` or `kubectl logs` |

## Sensitive Variables Checklist

These must NOT be committed to git:

- [ ] DB_PASSWORD
- [ ] REDIS_PASSWORD
- [ ] MCP_JWT_SECRET
- [ ] SECRET_KEY_BASE
- [ ] ANTHROPIC_API_KEY
- [ ] OPENAI_API_KEY
- [ ] GEMINI_API_KEY
- [ ] GROQ_API_KEY
- [ ] MISTRAL_API_KEY
- [ ] STRIPE_SECRET_KEY
- [ ] STRIPE_WEBHOOK_SECRET
- [ ] GITHUB_TOKEN
- [ ] GOOGLE_CLIENT_SECRET
- [ ] MICROSOFT_CLIENT_SECRET
- [ ] VAULT_TOKEN
- [ ] DOPPLER_TOKEN

**Use external secrets provider (Vault, Doppler, K8s).**

## Configuration Validation Checklist

Before deploying to production:

- [ ] All required variables set for environment
- [ ] No hardcoded secrets in code
- [ ] .env files git-ignored
- [ ] External secrets provider accessible
- [ ] Database connectivity test passes
- [ ] Redis connectivity test passes
- [ ] Meilisearch connectivity test passes
- [ ] All API keys valid (test keys for staging, live for prod)
- [ ] LOG_LEVEL appropriate for environment
- [ ] FORCE_SSL enabled in production
- [ ] TRACE_SAMPLE_RATE reduced in production (0.1)
- [ ] JWT_ALGORITHM is rs256 in production

## Essential Variables by Environment

### Development (Minimum)
```
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=postgres
DB_NAME=prismatic_dev
ANTHROPIC_API_KEY=sk-ant-test-key
MIX_ENV=dev
```

### Staging (Production-like)
```
DB_HOST=staging-db.internal
DB_POOL_SIZE=15
REDIS_HOST=staging-redis.internal
LOG_LEVEL=info
LOG_FORMAT=json
FORCE_SSL=true
TRACE_SAMPLE_RATE=0.5
(all via Doppler or Vault)
```

### Production (Most from Secrets)
```
MIX_ENV=prod
LOG_LEVEL=info
LOG_FORMAT=json
FORCE_SSL=true
TRACE_SAMPLE_RATE=0.1
URL_SCHEME=https

(All passwords/API keys from external provider)
```

## Commands

```bash
# Test configuration validation locally
iex -S mix
iex> Prismatic.Config.Schema.validate(:database, System.get_env())
{:ok, %{...}}

# Generate configuration docs
mix config.docs > /tmp/config.md

# Check Doppler secrets
doppler secrets list --project prismatic --config prod

# Check Vault secrets
vault kv list secret/prismatic/prod

# Check K8s secrets
kubectl get secrets -n prismatic
kubectl describe secret prismatic-secrets -n prismatic

# View application logs
fly logs | grep Configuration
kubectl logs -f deployment/prismatic | grep Configuration
```

## Environment Variable Names (Alphabetical)

```
ANTHROPIC_API_KEY      LLAMA_API_KEY          SECRET_KEY_BASE
ASSEMBLYAI_API_KEY     LOG_FORMAT             SESSION_TIMEOUT
CALENDAR_PROVIDER      LOG_LEVEL              STRIPE_PUBLIC_KEY
CLOUDFLARE_PURGE_API   MEILISEARCH_BATCH_SIZE STRIPE_SECRET_KEY
DB_HOST                MEILISEARCH_HOST       STRIPE_TRIAL_DAYS
DB_LOG                 MEILISEARCH_MASTER_KEY STRIPE_WEBHOOK_SECRET
DB_NAME                MEILISEARCH_TIMEOUT    TRACE_SAMPLE_RATE
DB_PASSWORD            MCP_JWT_SECRET         URL_SCHEME
DB_POOL_SIZE           MEETING_PROVIDER       VAULT_ADDR
DB_PORT                MISTRAL_API_KEY        VAULT_PATH
DB_PREPARE             OLLAMA_BASE_URL        VAULT_TOKEN
DB_STACKTRACE          OLLAMA_DEFAULT_MODEL   ZEEBE_BROKER_HOST
DB_STATEMENT_TIMEOUT   OPENAI_API_KEY
DB_TIMEOUT             PROMETHEUS_PORT
DB_USER                REDIS_DATABASE
DEEPGRAM_API_KEY       REDIS_HOST
DOPPLER_TOKEN          REDIS_PASSWORD
ECTO_IPV6              REDIS_POOL_SIZE
FORCE_SSL              REDIS_PORT
GEMINI_API_KEY         REDIS_SSL
GITHUB_CLIENT_ID       REDIS_TIMEOUT
GITHUB_CLIENT_SECRET   REDIS_URL
GITHUB_TOKEN           SECRET_KEY_BASE
GOOGLE_CLIENT_ID       SESSION_TIMEOUT
GOOGLE_CLIENT_SECRET   STRIPE_PUBLIC_KEY
GROQ_API_KEY           STRIPE_SECRET_KEY
IPINFO_API_KEY         STRIPE_TRIAL_DAYS
JWT_ALGORITHM          TELEMETRY_ENABLED
JWT_AUDIENCE           URL_SCHEME
JWT_EXPIRATION_HOURS   VAULT_ADDR
JWT_ISSUER             VAULT_PATH
JWT_REFRESH_HOURS      VAULT_TOKEN
LLM_DEFAULT_PROVIDER   ZEEBE_BROKER_HOST
LIVE_VIEW_SIGNING_SALT
```

## Quick Links

- **Architecture**: [docs/architecture/configuration-system.md](../architecture/configuration-system.md)
- **Deployment**: [docs/operations/configuration-deployment-guide.md](../operations/configuration-deployment-guide.md)
- **Naming Guide**: [docs/reference/environment-variable-naming-scheme.md](../reference/environment-variable-naming-scheme.md)
- **Summary**: [CONFIGURATION_SYSTEM_SUMMARY.md](../../CONFIGURATION_SYSTEM_SUMMARY.md)

---

**Keep this card handy during deployments. Print or bookmark it.**
