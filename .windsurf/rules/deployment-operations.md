# Deployment Operations Rules

**Trigger**: Manual (@deployment), `fly.*.toml`, `Dockerfile`
**Mode**: Model Decision

## Environments
- **Staging**: prismatic-staging.fly.dev (auto-deploy from develop)
- **Production**: prismatic-prod.fly.dev (manual from main)

## Pre-Deployment Checklist
```bash
# Quality Gates (MUST pass)
mix compile --warnings-as-errors --force
mix credo --strict
mix test
mix quality.gates

# Build Verification
docker build -t prismatic:latest .

# Database Migrations
mix ecto.migrate --dry-run
```

## Deployment Commands
```bash
# Staging
fly deploy --config fly.staging.toml

# Production (requires approval)
fly deploy --config fly.production.toml

# Status Check
fly status --config fly.production.toml

# Rollback (emergency)
fly releases rollback --config fly.production.toml
```

## Post-Deployment
```bash
# Health Check
curl -f https://prismatic-prod.fly.dev/health

# Log Monitoring
fly logs --config fly.production.toml

# Instance Status
fly status -a prismatic
```

## Rollback Triggers
- Health check failures
- Error rate spike (>1%)
- Latency increase (>50%)
- Memory/CPU anomalies
- User-reported critical issues

## Incident Response
1. **Rollback immediately** if production impact
2. **Notify team** via appropriate channels
3. **Preserve logs** for investigation
4. **Root cause analysis** within 24h
5. **Post-mortem** documentation

## Safety Rules
- NEVER deploy without passing all quality gates
- ALWAYS have rollback plan ready
- MONITOR for 15 minutes post-deploy
- DOCUMENT all production changes

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
