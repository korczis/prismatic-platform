+++
title = "/deploy"
weight = 920
[extra]
category = "Operations"
description = "Deployment to staging environment via GitLab CI/CD"
syntax = "/deploy [options]"
authority = "L3"
agent = "deploy-specialist"
status = "Production"
usage = "medium"
+++

## Overview

The **/deploy** command orchestrates application deployment to target environments with comprehensive health validation and automatic rollback capabilities. As the foundational deployment command in the Prismatic Platform, it provides the core deployment workflow that is extended by specialized commands like [/deploy-production](@/commands/deploy-production.md) for production-specific safety gates and [/deploy-unified](@/commands/deploy-unified.md) for consolidated multi-environment management.

The command implements a five-phase deployment protocol: pre-deployment validation (quality gates, clean working directory, dependency checks), database migration execution (with rollback preparation), application deployment (via [GitLab CI](@/glossary/gitlab-ci.md)/CD pipeline or direct Fly.io deployment), health check execution (endpoint probing, response time validation, error rate monitoring), and post-deployment monitoring (continuous health surveillance with automatic alert triggers).

This command operates under the **L3** authority level and is executed by the `deploy-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard. The deploy specialist agent coordinates with infrastructure agents for environment-specific operations while maintaining a consistent deployment protocol across all target environments.

Deployment strategy selection is a key capability. The command supports three strategies: **rolling** (default -- instances replaced gradually with zero-downtime), **blue-green** (new version deployed alongside old, traffic switched atomically), and **canary** (new version receives a fraction of traffic for validation before full rollout). Strategy selection depends on the risk profile of the changes being deployed and the criticality of the target environment.

## Architecture

### Deployment Pipeline

```
/deploy [environment] [version] [strategy]
    |
    v
PHASE 1: PRE-DEPLOYMENT VALIDATION (< 30s)
    +-- Clean working directory (git status)
    +-- Quality gates pass
    +-- Dependencies resolved
    +-- Version tag verified
    +-- Rollback path prepared
    |
    v
PHASE 2: DATABASE MIGRATIONS (variable)
    +-- Migration compatibility check
    +-- Backup current state
    +-- Execute pending migrations
    +-- Verify migration success
    |
    v
PHASE 3: APPLICATION DEPLOYMENT (30-120s)
    +-- Build release (mix release)
    +-- Deploy via selected strategy
    +-- Monitor deployment progress
    +-- Wait for healthy instances
    |
    v
PHASE 4: HEALTH CHECK EXECUTION (10-30s)
    +-- Endpoint availability verification
    +-- Response time validation (< 250ms)
    +-- Error rate check (0% target)
    +-- Database connectivity confirmation
    +-- LiveView WebSocket verification
    |
    v
PHASE 5: POST-DEPLOYMENT MONITORING (ongoing)
    +-- Continuous health surveillance
    +-- Performance metric collection
    +-- Auto-rollback trigger monitoring
    +-- Deployment event logging
```

### Deployment Strategies

| Strategy | Description | Use Case | Risk Level |
|----------|-------------|----------|------------|
| **Rolling** | Instances replaced gradually | Standard deployments, backward-compatible changes | Low |
| **Blue-Green** | Full parallel deployment, atomic switch | Database schema changes, major version updates | Medium |
| **Canary** | Gradual traffic shift to new version | High-risk changes, new feature validation | Low-Medium |

## Usage

### Standard Deployment

```bash
# Deploy latest to staging (most common)
/deploy staging

# Deploy specific version to staging
/deploy staging v2.1.0

# Deploy to production (redirects to /deploy-production for safety)
/deploy production v2.1.0
```

### Strategy Selection

```bash
# Rolling deployment (default)
/deploy staging v2.1.0 rolling

# Blue-green deployment
/deploy staging v2.1.0 blue-green

# Canary deployment
/deploy staging latest canary
```

### Monitoring and Rollback

```bash
# Check deployment status
/deploy status

# Rollback last deployment
/deploy rollback staging

# View deployment logs
/deploy logs staging
```

## Options & Parameters

| Parameter | Position | Required | Type | Default | Description |
|-----------|----------|----------|------|---------|-------------|
| **environment** | $1 | Yes | string | -- | Target environment: staging, production |
| **version** | $2 | No | string | `latest` | Version to deploy (tag or "latest") |
| **strategy** | $3 | No | string | `rolling` | Deployment strategy: rolling, blue-green, canary |

## Execution Flow

### Staging Deployment

```
/deploy staging
    |
    v
PRE-FLIGHT (< 10s)
    +-- Verify staging config exists (fly.staging.toml)
    +-- Check Fly.io credentials
    +-- Validate clean working directory
    +-- Run quick quality gates
    |
    v
BUILD & DEPLOY (30-120s)
    +-- Build Docker image from Dockerfile
    +-- Push to Fly.io registry
    +-- Execute rolling deployment
    +-- Monitor instance health
    |
    v
VALIDATE (< 10s)
    +-- GET /health -> expect 200
    +-- Response time < 250ms
    +-- No error responses
    |
    v
REPORT
    +-- Deployment success/failure
    +-- Performance metrics
    +-- Environment URL
```

### Quality Gate Integration

```bash
# Automatic pre-deployment quality validation
mix compile --warnings-as-errors --force  # Zero warnings
mix credo --strict                         # All style checks
mix test                                   # All tests passing
mix quality.gates --quick                  # Fast quality check
```

## Integration Points

| Component | Relationship | Details |
|-----------|-------------|---------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `deploy-specialist` agent | Agent coordinates deployment workflow |
| [AIAD](@/glossary/aiad.md) Registry | Command specification | Operations category, L3 authority |
| [Quality Gates](@/glossary/quality-gates.md) | Pre-deployment validation | Blocking gate -- deployment aborted on failure |
| [Telemetry](@/glossary/telemetry.md) | Deployment [metrics](@/glossary/metrics.md) | Build time, deploy time, health check results |
| [GitLab CI](@/glossary/gitlab-ci.md)/CD | Pipeline integration | CI/CD triggered deployments |
| [Fly.io](@/glossary/fly-io.md) | Infrastructure provider | Application hosting platform |
| Page Load Performance | Post-deployment check | All pages must load < 250ms |

### CI/CD Pipeline

```yaml
# .gitlab-ci.yml
deploy_staging:
  stage: deploy
  script:
    - 'flyctl deploy --config fly.staging.toml'
  environment:
    name: staging
    url: https://prismatic-staging.fly.dev
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
```

### Health Check Implementation

```elixir
# Health endpoint implementation
defmodule PrismaticWeb.HealthController do
  use PrismaticWeb, :controller

  def check(conn, _params) do
    health = %{
      status: "available",
      database: check_database(),
      uptime: System.uptime(),
      version: Application.spec(:prismatic, :vsn)
    }

    json(conn, health)
  end
end
```

## Best Practices

1. **Always deploy to staging first** -- Use the staging environment to validate builds, migrations, and functionality before considering production deployment.

2. **Use canary for risky changes** -- When deploying changes that modify critical paths (authentication, payment processing, data schemas), use the canary strategy to validate with a subset of traffic.

3. **Verify health checks pass locally** -- Run `curl localhost:4000/health` locally before deploying to catch obvious issues early.

4. **Review migration compatibility** -- Ensure database migrations are backward-compatible for rolling deployments. The old version must work with the new schema during the transition period.

5. **Monitor post-deployment metrics** -- Watch response times, error rates, and resource usage for at least an hour after deployment.

6. **Have rollback ready** -- Before every deployment, verify that the rollback procedure works. Test it on staging periodically.

## Error Handling

| Error | Cause | Resolution |
|-------|-------|------------|
| `BUILD_FAILED` | Docker build or mix release failure | Check build logs; fix compilation errors |
| `DEPLOY_TIMEOUT` | Deployment exceeded time limit | Check instance health; review resource allocation |
| `HEALTH_CHECK_FAILED` | Post-deploy health endpoint failure | Trigger rollback; investigate application logs |
| `MIGRATION_FAILED` | Database migration error | Rollback migration; fix schema issue; retry |
| `QUALITY_GATES_BLOCKED` | Pre-deployment quality check failure | Fix quality violations before retrying |
| `FLY_AUTH_ERROR` | Fly.io authentication failure | Refresh credentials with `fly auth login` |

### Rollback Procedure

```bash
# Automatic rollback on health check failure
# (configured in deployment coordinator)

# Manual rollback
/deploy rollback staging

# Fly.io direct rollback
fly releases --app prismatic-staging
fly deploy --image <previous-image> --app prismatic-staging
```

## Advanced Usage

### Custom Deployment Scripts

```bash
# scripts/deploy.sh
#!/bin/bash
ENVIRONMENT=${1:-staging}
VERSION=${2:-latest}

echo "Deploying $VERSION to $ENVIRONMENT..."

# Quality gates
mix quality.gates --quick || exit 1

# Deploy
case $ENVIRONMENT in
  staging)
    flyctl deploy --config fly.staging.toml
    ;;
  production)
    echo "Use /deploy-production for production deployments"
    exit 1
    ;;
esac

# Health check
sleep 5
curl -f "https://prismatic-${ENVIRONMENT}.fly.dev/health" || exit 1

echo "Deployment successful!"
```

### Multi-App Deployment

```elixir
# Deploy multiple umbrella apps independently
config :prismatic_deploy,
  apps: [
    %{name: :prismatic_web, port: 4000, fly_app: "prismatic"},
    %{name: :prismatic_api, port: 4004, fly_app: "prismatic-api"}
  ]
```

### Deployment Telemetry

```elixir
# Telemetry events emitted during deployment
:telemetry.execute(
  [:prismatic, :deploy, :start],
  %{system_time: System.system_time()},
  %{environment: :staging, version: "v2.1.0", strategy: :rolling}
)
```

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for deployment without quality validation. Quality gates must pass before any deployment proceeds. Health checks are mandatory, not optional. Failed deployments trigger automatic investigation, not silent acceptance.
- **NO DOUBTS**: Full pre-deployment verification through quality gates and clean working directory checks. Post-deployment health validated through active endpoint probing. Every deployment creates a traceable audit trail with timestamps, versions, and outcomes.

## Related Commands

- [/deploy-production](@/commands/deploy-production.md) - Production deployment with enhanced safety checks
- [/deploy-unified](@/commands/deploy-unified.md) - Unified deployment control for all environments
- [/deploy-meilisearch](@/commands/deploy-meilisearch.md) - Meilisearch search engine deployment
- [/quality-gates](@/commands/quality-gates.md) - Quality gate enforcement
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/emergency](@/commands/emergency.md) - Emergency response for deployment failures
