---
name: deploy-production
description: health monitoring, and rollback capability.
---

# /deploy-production - Production Deployment Command

**Purpose**: Deploy Prismatic Platform to Fly.io production with comprehensive pre-flight checks,
health monitoring, and rollback capability.

## Command Usage

```bash
/deploy-production [--skip-checks] [--skip-tests] [--force]
```

## Pre-Flight Checklist

Before deploying to production, this command performs:

1. **Code Quality Checks**
  - ✅ `mix format --check-formatted`
  - ✅ `mix credo --strict`
  - ✅ `mix dialyzer` (if available)
1. **Test Suite**
  - ✅ Run full test suite: `mix test`
  - ✅ Check test coverage (minimum 80%)
  - ✅ Run property-based tests
1. **Security Audit**
  - ✅ `mix deps.audit` - Check for vulnerable dependencies
  - ✅ `mix sobelow --config` - Security analysis
1. **Build Verification**
  - ✅ Verify Dockerfile exists and is valid
  - ✅ Check esbuild configuration
  - ✅ Verify Phoenix release configuration
1. **Environment Verification**
  - ✅ Check `FLY_API_TOKEN` is set
  - ✅ Verify fly.toml configuration
  - ✅ Check database connection (DATABASE_URL)
  - ✅ Verify SECRET_KEY_BASE is set

## Deployment Process

### Step 1: Build Optimization Check

```elixir
# Verify esbuild is configured (not webpack)
File.exists?("apps/prismatic_web/assets/build.js")

# Check Docker cache mounts
grep -q "mount=type=cache" Dockerfile
```

### Step 2: Deploy with Monitoring

```bash
# Deploy to Fly.io with release command
fly deploy --remote-only --strategy rolling

# Monitor deployment
fly logs --app prismatic
```

### Step 3: Health Verification

```bash
# Wait for health checks to pass
fly status --app prismatic

# Verify application is responding
curl -f https://prismatic-prod.fly.dev/health
```

### Step 4: Cluster Verification

```bash
# Verify clustering is working (if multiple machines)
fly ssh console --app prismatic -C "bin/prismatic remote"
# Then: Node.list()
```

## Rollback Procedure

If deployment fails or issues are detected:

```bash
# Quick rollback to previous version
fly releases rollback --app prismatic

# Or scale down to 0 for emergency stop
fly scale count 0 --app prismatic
```

## Post-Deployment Verification

1. **Application Health**
  - Check /health endpoint
  - Verify LiveView connections
  - Test critical user journeys
1. **Performance Metrics**
  - Check response times
  - Monitor memory usage
  - Verify database connection pool
1. **Clustering Status**
  - Verify node connectivity
  - Check distributed task execution
  - Test failover scenarios

## Deployment Workflow

```mermaid
graph TD
    A[Start Deployment] --> B{Pre-Flight Checks}
    B -->|Pass| C[Build Docker Image]
    B -->|Fail| Z[Stop - Fix Issues]
    C --> D[Push to Fly.io]
    D --> E[Run Migrations]
    E --> F[Health Checks]
    F -->|Pass| G[Success]
    F -->|Fail| H[Automatic Rollback]
    H --> Z
    G --> I[Post-Deploy Verification]
```

## Environment Variables Required

```bash
# Fly.io
FLY_API_TOKEN=<your-fly-api-token>

# Application
SECRET_KEY_BASE=<generated-secret>
DATABASE_URL=postgres://...
PHX_HOST=prismatic-prod.fly.dev

# Clustering
RELEASE_COOKIE=<secret-cookie>
DNS_CLUSTER_QUERY=prismatic.internal

# Meilisearch
MEILISEARCH_URL=http://prismatic-meilisearch.internal:7700
MEILISEARCH_API_KEY=<api-key>
```

## Flags

- `--skip-checks`: Skip pre-flight quality checks (not recommended)
- `--skip-tests`: Skip test suite execution (not recommended)
- `--force`: Force deployment even if checks fail (use with extreme caution)

## Example Output

```
🚀 Starting production deployment...

✅ Pre-flight checks
   ✓ Code formatting
   ✓ Credo analysis
   ✓ Test suite (148 tests, 0 failures)
   ✓ Security audit
   ✓ Dependencies check

🏗️  Building Docker image
   ✓ esbuild compilation (2.3s)
   ✓ Mix dependencies (cached)
   ✓ Application compilation (cached)
   ✓ Release build (12.4s)

📦 Deploying to Fly.io
   ✓ Image pushed
   ✓ Release command executed (migrations)
   ✓ Machine health checks passed

🎯 Post-deployment verification
   ✓ Application responding
   ✓ Clustering active (2 nodes)
   ✓ Health endpoint: 200 OK

✅ Deployment successful!
   URL: https://prismatic-prod.fly.dev
   Machines: 2 running
   Version: v23 (rolled out in 45s)
```

## Troubleshooting

### Build Failures

```bash
# Check build logs
fly logs --app prismatic

# SSH into builder
fly ssh console --app prismatic
```

### Health Check Failures

```bash
# Check application logs
fly logs --app prismatic

# Verify configuration
fly config show --app prismatic
```

### Clustering Issues

```bash
# Check node connectivity
fly ssh console --app prismatic -C "bin/prismatic remote"
> Node.list()
> :net_adm.names()
```

## Related Commands

- `/deploy-meilisearch` - Deploy standalone Meilisearch
- `/rollback-production` - Rollback to previous version
- `/scale-production` - Scale machines up/down

## Implementation

This command orchestrates multiple specialized agents:

- **Fly.io Deployment Specialist** - Handle Fly.io operations
- **Docker Build Specialist** - Optimize Docker builds
- **Health Monitor** - Verify deployment health
- **Clustering Specialist** - Manage Elixir clustering

## Success Criteria

- ✅ All pre-flight checks pass
- ✅ Docker image builds successfully
- ✅ Deployment completes without errors
- ✅ Health checks pass
- ✅ Clustering is operational (if configured)
- ✅ Application responds to requests
- ✅ No errors in logs for 5 minutes post-deploy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
