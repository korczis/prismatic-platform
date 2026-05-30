# Configuration Deployment Guide

Production-ready configuration for Prismatic Platform releases at any version.

## Quick Start: Deploy to Fly.io

### Step 1: Prepare Secrets

```bash
# Create Doppler project for prod secrets
doppler setup --project prismatic --config prod

# Or use Fly.io secrets directly
fly secrets set DB_HOST=your-db-host DB_PORT=5432 ...
```

### Step 2: Release and Deploy

```bash
# Build release
mix release

# Deploy to Fly.io (secrets automatically injected)
fly deploy

# Verify startup
fly logs
```

### Step 3: Verify Configuration

```bash
# Check that config was loaded
fly logs | grep "Configuration loaded"

# Test endpoints
curl https://prismatic.fly.dev/health
```

## Environment-Specific Deployment

### Development: Local Machine

```bash
# 1. Copy template
cp .env.template .env.local

# 2. Fill in local values
cat .env.local
# DB_HOST=localhost
# ANTHROPIC_API_KEY=sk-ant-...

# 3. Start server
mix phx.server
```

### Staging: Cloud Deployment (Similar to Production)

```bash
# 1. Deploy to staging environment
fly deploy --config fly.staging.toml

# 2. Set environment variable
fly secrets set MIX_ENV=staging -c fly.staging.toml

# 3. Load staging-specific defaults
# .env.staging is loaded automatically at startup

# 4. Override with secrets provider
fly secrets set DB_HOST=staging-db.example.com -c fly.staging.toml
```

### Production: High-Availability Deployment

```bash
# 1. Create Doppler project
doppler setup --project prismatic --config prod

# 2. Add all production secrets
doppler secrets set DB_HOST=prod-db.internal
doppler secrets set DB_PASSWORD=secure_password
doppler secrets set ANTHROPIC_API_KEY=sk-ant-prod-key
doppler secrets set STRIPE_SECRET_KEY=sk_live_xxx
... (all 40+ configuration values)

# 3. Deploy release
fly deploy --config fly.prod.toml

# 4. Doppler token injected via fly.toml:
cat fly.prod.toml | grep -A2 DOPPLER_TOKEN
# env:
#   DOPPLER_TOKEN = "{{ .DOPPLER_TOKEN }}"

# 5. Verify
fly logs --config fly.prod.toml | grep "Configuration loaded"
```

## Configuration Validation Checklist

Before deploying to production:

```bash
# 1. Check all required variables are set
./scripts/validate-config prod

# 2. Verify type coercion works
iex -S mix
iex> Prismatic.Config.Schema.validate(:database, System.get_env())
{:ok, %{...}}

# 3. Validate secret provider connectivity
iex> Prismatic.Config.Provider.test_vault_connectivity()
:ok

# 4. Test database connectivity
iex> Prismatic.Repo.query("SELECT 1")
{:ok, ...}

# 5. Test Redis connectivity
iex> Prismatic.Redis.ping()
:ok

# 6. Test Meilisearch connectivity
iex> Prismatic.Meilisearch.health()
:ok
```

## Secrets Management Patterns

### Pattern 1: Doppler (Recommended for Most Teams)

**Setup**:
```bash
# Install CLI
brew install doppler
# or: curl https://install.doppler.com/sh | sh

# Login
doppler login

# Create project
doppler projects create prismatic
doppler configs create prod
```

**Add secrets**:
```bash
# Interactive mode
doppler open --project prismatic --config prod

# Or CLI
doppler secrets set --project prismatic --config prod \
  DB_PASSWORD=secure_password \
  ANTHROPIC_API_KEY=sk-ant-xxx

# List secrets
doppler secrets list --project prismatic --config prod
```

**Deploy**:
```bash
# fly.toml configuration
[env.prod]
[[services]]
  ports = [{handlers = ["http"], port = 4000}]

[env.prod.env]
MIX_ENV = "prod"
DOPPLER_TOKEN = "{{ .DOPPLER_TOKEN }}"
```

**Verification**:
```bash
# Doppler CLI shows all secrets
doppler secrets list --project prismatic --config prod

# Validate in deployed app
fly logs | grep "Configuration loaded"
```

### Pattern 2: Kubernetes Secrets (K8s Native)

**Setup**:
```bash
# Create namespace
kubectl create namespace prismatic

# Create secrets
kubectl create secret generic prismatic-secrets \
  --from-literal=DB_HOST=postgres.prismatic.svc.cluster.local \
  --from-literal=DB_PORT=5432 \
  --from-literal=DB_USER=prismatic \
  --from-literal=DB_PASSWORD=secure_password \
  --from-literal=ANTHROPIC_API_KEY=sk-ant-xxx \
  -n prismatic

# Create ConfigMap for non-sensitive values
kubectl create configmap prismatic-config \
  --from-literal=MIX_ENV=prod \
  --from-literal=LOG_LEVEL=info \
  --from-literal=LOG_FORMAT=json \
  -n prismatic
```

**Deploy**:
```yaml
# deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: prismatic
  namespace: prismatic
spec:
  template:
    spec:
      containers:
      - name: prismatic
        image: prismatic:19.2.0
        ports:
        - containerPort: 4000
        
        # Load secrets from secret
        envFrom:
        - secretRef:
            name: prismatic-secrets
        
        # Load config from ConfigMap
        - configMapRef:
            name: prismatic-config
        
        # Liveness probe (waits for config validation)
        livenessProbe:
          httpGet:
            path: /health
            port: 4000
          initialDelaySeconds: 30
          periodSeconds: 10
```

**Verification**:
```bash
# Check secrets loaded in pod
kubectl exec -it pod/prismatic-xxx -n prismatic -- \
  env | grep DB_PASSWORD

# Check logs
kubectl logs -f deployment/prismatic -n prismatic | \
  grep "Configuration loaded"
```

### Pattern 3: Vault (Self-Hosted, Enterprise)

**Setup**:
```bash
# Initialize Vault (one-time)
vault operator init
vault operator unseal

# Enable KV secrets engine
vault secrets enable -path=secret kv-v2

# Create policy
vault policy write prismatic - <<EOF
path "secret/data/prismatic/prod/*" {
  capabilities = ["read", "list"]
}
EOF

# Create AppRole for automated access
vault auth enable approle
vault write auth/approle/role/prismatic-prod \
  policies="prismatic" \
  bind_secret_id=true

# Get credentials
vault read auth/approle/role/prismatic-prod/role-id
vault write -f auth/approle/role/prismatic-prod/secret-id
```

**Add secrets**:
```bash
vault kv put secret/prismatic/prod \
  DB_HOST=postgres.internal \
  DB_PASSWORD=secure_password \
  ANTHROPIC_API_KEY=sk-ant-xxx \
  STRIPE_SECRET_KEY=sk_live_xxx
```

**Deploy**:
```bash
# Set environment variables for release
export VAULT_ADDR=https://vault.example.com:8200
export VAULT_ROLE_ID=xxx
export VAULT_SECRET_ID=xxx
export VAULT_PATH=secret/data/prismatic/prod

# Or use K8s auth (recommended)
# vault auth enable kubernetes
# vault write auth/kubernetes/config kubernetes_host=...
```

**Verification**:
```bash
# List stored secrets
vault kv list secret/prismatic/prod

# Check pod's access
kubectl exec -it pod/prismatic-xxx -- \
  vault kv list secret/prismatic/prod
```

## Multi-Region Deployment

### Fly.io Multi-Region Setup

```bash
# Deploy to multiple regions
fly deploy --regions sfo,iad,lhr

# Each region loads configuration:
# 1. .env.prod (shared defaults)
# 2. System env vars (region-specific via Fly secrets)
# 3. Doppler (global secrets, same across regions)

# Region-specific overrides:
fly secrets set -a prismatic-sfo REGION=sfo
fly secrets set -a prismatic-iad REGION=iad
fly secrets set -a prismatic-lhr REGION=lhr
```

### Kubernetes Multi-Cluster Setup

```bash
# Primary cluster
kubectl apply -f deployment.yaml

# Secondary cluster
# Same deployment.yaml, but secrets can differ per cluster
kubectl apply -f deployment.yaml -n prismatic

# Each cluster loads from its local Doppler project:
kubectl set env deployment/prismatic \
  DOPPLER_TOKEN="dp_prod_cluster_2_token" \
  -n prismatic
```

## Monitoring Configuration Health

### Health Check Endpoint

```elixir
# lib/prismatic_web/controllers/health_controller.ex
defmodule PrismaticWeb.HealthController do
  def health(conn, _params) do
    config_status = check_config_health()
    
    json(conn, %{
      status: "ok",
      configuration: config_status,
      timestamp: DateTime.utc_now()
    })
  end
  
  defp check_config_health do
    %{
      database: check_database(),
      redis: check_redis(),
      meilisearch: check_meilisearch(),
      secrets: check_secrets_provider()
    }
  end
end
```

### Monitoring Configuration Validation

```bash
# Log successful startup
docker logs prismatic | grep "Configuration loaded successfully"

# Alert on validation failures
docker logs prismatic | grep "Configuration validation failed"

# Monitor secrets provider connectivity
docker logs prismatic | grep "Failed to load.*secrets"
```

## Rollback Configuration Changes

### Scenario: Bad configuration deployed

```bash
# 1. Identify previous good configuration
fly history

# 2. Revert to previous release (which had good config)
fly releases list
fly deploy --image sha:abc123

# 3. Or manually fix and redeploy
doppler secrets set DB_HOST=correct_host
fly deploy
```

## Troubleshooting Configuration Issues

### Issue: Application won't start with "Configuration validation failed"

```bash
# 1. Check logs for specific error
fly logs | grep -A20 "Configuration validation failed"

# 2. Verify required variables are set
fly secrets list | grep DB_

# 3. Check .env file syntax
cat .env.prod | head -20

# 4. Test locally
MIX_ENV=prod mix run -e "IO.inspect(System.get_env())"
```

### Issue: "Could not load Doppler secrets"

```bash
# 1. Verify Doppler token is set
echo $DOPPLER_TOKEN

# 2. Check Doppler CLI connectivity
doppler secrets list --project prismatic --config prod

# 3. Verify token has correct permissions
doppler run -c prod -- env | head

# 4. Check network from deployment environment
fly ssh console
curl https://api.doppler.com/v3/...
```

### Issue: "Database connection refused"

```bash
# 1. Verify database host is correct
echo $DB_HOST

# 2. Test connectivity from pod
fly ssh console
nc -zv $DB_HOST $DB_PORT

# 3. Check database logs
kubectl logs -f service/postgres -n prismatic

# 4. Verify database is running
fly apps info postgres
```

## Configuration Migration (Version Upgrade)

When upgrading Prismatic versions, configuration schema may change:

```bash
# 1. Review changelog for new configuration options
cat CHANGELOG.md | grep -i config

# 2. Update configuration
doppler secrets set NEW_OPTION=value

# 3. Validate against new schema
iex -S mix
iex> Prismatic.Config.Schema.schema(:database, :prod)

# 4. Deploy new release
fly deploy
```

## Documentation Generation

Auto-generate environment variable documentation:

```bash
# Generate markdown for all configuration domains
mix config.generate_docs > docs/CONFIGURATION.md

# Generate specific domain
mix config.generate_docs database > /tmp/database-config.md

# Include in deployment checklist
cat docs/CONFIGURATION.md > deployment/CHECKLIST.md
```

## References

- [Configuration System Architecture](../architecture/configuration-system.md)
- [ZERO Pillar: Runtime Error Prevention](../../.aiad/policies/zero-zero-error-runtime-operations.policy.md)
- [Production Validation Doctrine](../../.aiad/policies/production-validation-doctrine.policy.md)
- [Security Policies & SEAL](../../.aiad/policies/seal-security-enforcement.policy.md)
