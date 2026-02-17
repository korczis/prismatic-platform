# Prismatic Perimeter - Production Deployment Guide

**Version**: 1.0.0  
**Platform**: Fly.io  
**Last Updated**: 2026-01-01  
**Environment**: Staging + Production

## Quick Start

```bash
# Install Fly.io CLI
curl -L https://fly.io/install.sh | sh

# Authenticate
fly auth login

# Deploy to staging
fly deploy --config fly.staging.toml

# Deploy to production
fly deploy --config fly.production.toml
```

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Prerequisites](#prerequisites)
3. [Environment Setup](#environment-setup)
4. [Database Configuration](#database-configuration)
5. [Secrets Management](#secrets-management)
6. [First Deployment](#first-deployment)
7. [Zero-Downtime Deployments](#zero-downtime-deployments)
8. [Health Checks](#health-checks)
9. [Monitoring & Logging](#monitoring--logging)
10. [Rollback Procedures](#rollback-procedures)
11. [Troubleshooting](#troubleshooting)
12. [Security Checklist](#security-checklist)

---

## Architecture Overview

### Deployment Topology

```
┌─────────────────────────────────────────────────────────────┐
│                     Fly.io Edge Network                      │
│                    (Global Anycast CDN)                      │
└────────────────────────┬────────────────────────────────────┘
                         │ HTTPS (Auto SSL/TLS)
              ┌──────────▼────────────────────┐
              │    Load Balancer              │
              │    - Health Checks            │
              │    - SSL Termination          │
              │    - DDoS Protection          │
              └──────────┬────────────────────┘
                         │
         ┌───────────────┴────────────────┐
         │                                │
┌────────▼────────┐            ┌─────────▼────────┐
│  Instance 1     │            │  Instance 2      │
│  (Frankfurt)    │            │  (Frankfurt)     │
│  - Phoenix App  │            │  - Phoenix App   │
│  - LiveView     │            │  - LiveView      │
│  - Clustering   │◄──────────►│  - Clustering    │
└────────┬────────┘            └─────────┬────────┘
         │                               │
         │     ┌─────────────────────────┘
         │     │
┌────────▼─────▼────┐
│  PostgreSQL        │
│  (Fly Postgres)    │
│  - IPv6 Native     │
│  - Automated       │
│    Backups         │
└────────────────────┘
```

### Infrastructure Components

- **Application Servers**: 2+ Elixir/Phoenix instances
- **Database**: Fly Postgres with automated backups
- **CDN**: Fly.io global edge network
- **Storage**: Persistent volumes for application data
- **Monitoring**: Built-in health checks + Telemetry

---

## Prerequisites

### Required Tools

```bash
# Fly.io CLI (v0.1.0+)
curl -L https://fly.io/install.sh | sh
fly version

# Elixir (1.19+)
elixir --version

# Docker (for local testing)
docker --version
```

### Required Accounts

1. **Fly.io Account** - Sign up at https://fly.io
2. **GitLab Account** - For CI/CD pipeline
3. **MaxMind Account** (optional) - For GeoIP2 data

---

## Environment Setup

### 1. Create Applications

```bash
# Staging
fly apps create prismatic-staging --org personal

# Production
fly apps create prismatic-production --org personal
```

### 2. Provision PostgreSQL

```bash
# Staging database
fly postgres create \
  --name prismatic-staging-db \
  --region fra \
  --vm-size shared-cpu-1x \
  --volume-size 10

# Production database
fly postgres create \
  --name prismatic-production-db \
  --region fra \
  --vm-size dedicated-cpu-2x \
  --volume-size 50
```

### 3. Attach Databases

```bash
# Staging
fly postgres attach \
  --app prismatic-staging \
  prismatic-staging-db

# Production  
fly postgres attach \
  --app prismatic-production \
  prismatic-production-db
```

---

## Secrets Management

### Required Secrets

```bash
# Generate secrets
SECRET_KEY_BASE=$(mix phx.gen.secret)
RELEASE_COOKIE=$(mix phx.gen.secret)
```

### Set Secrets - Staging

```bash
fly secrets set \
  --app prismatic-staging \
  SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  RELEASE_COOKIE="$RELEASE_COOKIE" \
  MCP_TOKEN="staging-mcp-token-change-in-production" \
  JWT_SECRET="staging-jwt-secret-change-in-production"
```

### Set Secrets - Production

```bash
fly secrets set \
  --app prismatic-production \
  SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  RELEASE_COOKIE="$RELEASE_COOKIE" \
  MCP_TOKEN="$(openssl rand -base64 48)" \
  JWT_SECRET="$(openssl rand -base64 48)" \
  ANTHROPIC_API_KEY="your-anthropic-key" \
  OPENAI_API_KEY="your-openai-key" \
  MAXMIND_LICENSE_KEY="your-maxmind-key" \
  STRIPE_SECRET_KEY="your-stripe-secret" \
  STRIPE_PUBLISHABLE_KEY="your-stripe-public" \
  STRIPE_WEBHOOK_SECRET="your-stripe-webhook-secret"
```

### Optional Services

```bash
# Email (Mailgun)
fly secrets set \
  --app prismatic-production \
  MAILGUN_API_KEY="your-mailgun-key" \
  MAILGUN_DOMAIN="your-domain.com"

# Visitor Intelligence (IPinfo)
fly secrets set \
  --app prismatic-production \
  IPINFO_API_KEY="your-ipinfo-key"
```

---

## Database Configuration

### Run Migrations

```bash
# Staging
fly ssh console --app prismatic-staging -C "/app/bin/prismatic eval 'Prismatic.Release.migrate()'"

# Production
fly ssh console --app prismatic-production -C "/app/bin/prismatic eval 'Prismatic.Release.migrate()'"
```

### Create Initial Admin User

```bash
# Connect to production console
fly ssh console --app prismatic-production

# Inside console
/app/bin/prismatic remote

# Create admin user
Prismatic.Accounts.create_admin_user(%{
  email: "admin@example.com",
  password: "secure-password-here"
})
```

---

## First Deployment

### Deploy Staging

```bash
# Deploy to staging
fly deploy --config fly.staging.toml

# Monitor deployment
fly logs --app prismatic-staging

# Verify health
curl https://prismatic-staging.fly.dev/health/ready
```

### Deploy Production

```bash
# Deploy to production
fly deploy --config fly.production.toml

# Monitor deployment
fly logs --app prismatic-production

# Verify health
curl https://prismatic-production.fly.dev/health/ready
```

---

## Zero-Downtime Deployments

### Rolling Update Strategy

1. **Build new image** - Docker multi-stage build
2. **Deploy to canary** - Single instance receives new code
3. **Health check** - Liveness + readiness probes
4. **Gradual rollout** - 10% → 50% → 100%
5. **Auto-rollback** - On health check failure

### Deployment Command

```bash
fly deploy --config fly.production.toml --ha --strategy rolling
```

### Manual Canary Deployment

```bash
# Deploy single instance for testing
fly deploy --config fly.production.toml --ha=false

# Wait 5 minutes, monitor metrics
fly logs --app prismatic-production

# If successful, scale to full capacity
fly scale count 2 --region fra --app prismatic-production
```

---

## Health Checks

### Endpoint Types

1. **Liveness Probe** (`/health/live`)
   - Fast check - application responding
   - Does NOT check database
   - Used for restart decisions

2. **Readiness Probe** (`/health/ready`)
   - Comprehensive check - app + database + dependencies
   - Used for routing decisions
   - Returns 503 if dependencies unavailable

### Test Health Checks

```bash
# Liveness
curl https://prismatic-production.fly.dev/health/live

# Readiness
curl https://prismatic-production.fly.dev/health/ready

# Full health report
curl https://prismatic-production.fly.dev/health.json
```

### Health Check Configuration

Configured in `fly.*.toml`:

```toml
[[http_service.checks]]
  interval = '15s'       # Check every 15 seconds
  timeout = '5s'         # Fail after 5 seconds
  grace_period = '180s'  # Wait 3 minutes after start
  method = 'GET'
  path = '/health/live'
  protocol = 'http'
```

---

## Monitoring & Logging

### View Logs

```bash
# Real-time logs
fly logs --app prismatic-production

# Filter by region
fly logs --app prismatic-production --region fra

# Historical logs
fly logs --app prismatic-production --since 1h
```

### Application Metrics

```bash
# CPU and memory usage
fly status --app prismatic-production

# Request metrics
fly dashboard --app prismatic-production
```

### Prometheus Metrics

Available at `/metrics` endpoint:

```bash
curl https://prismatic-production.fly.dev/metrics
```

---

## Rollback Procedures

### Automatic Rollback

Fly.io automatically rolls back if:
- Health checks fail for >3 attempts
- Application crashes on startup
- Deployment exceeds timeout

### Manual Rollback

```bash
# List recent releases
fly releases --app prismatic-production

# Rollback to previous version
fly releases rollback --app prismatic-production

# Rollback to specific version
fly releases rollback v15 --app prismatic-production
```

### Emergency Procedures

```bash
# Scale down problematic instance
fly scale count 1 --app prismatic-production

# Suspend deployment
fly suspend --app prismatic-production

# Resume from known good state
fly resume --app prismatic-production
```

---

## Troubleshooting

### Application Won't Start

```bash
# Check build logs
fly logs --app prismatic-production

# SSH into instance
fly ssh console --app prismatic-production

# Check release compilation
/app/bin/prismatic rpc 'IO.inspect(Application.started_applications())'
```

### Database Connection Issues

```bash
# Test database connectivity
fly postgres connect --app prismatic-production-db

# Check connection string
fly ssh console --app prismatic-production -C "env | grep DATABASE_URL"
```

### Memory Issues

```bash
# Check current memory usage
fly vm status --app prismatic-production

# Scale up memory
fly scale memory 8192 --app prismatic-production
```

### High CPU Usage

```bash
# Connect to remote console
fly ssh console --app prismatic-production
/app/bin/prismatic remote

# Check process info
:observer.start()
```

---

## Security Checklist

### Pre-Deployment

- [ ] All secrets set via `fly secrets`
- [ ] SECRET_KEY_BASE generated securely
- [ ] Database credentials rotated
- [ ] HTTPS enforced (force_https = true)
- [ ] CORS configured correctly
- [ ] Rate limiting enabled
- [ ] CSP headers configured

### Post-Deployment

- [ ] Health endpoints responding
- [ ] SSL certificate valid
- [ ] Database backups enabled
- [ ] Monitoring alerts configured
- [ ] Firewall rules verified
- [ ] Audit logging enabled

### Ongoing

- [ ] Regular security updates
- [ ] Dependency vulnerability scans
- [ ] Access log reviews
- [ ] Penetration testing (quarterly)

---

## GitLab CI/CD Integration

### Required Variables

Set in GitLab CI/CD → Settings → Variables:

```
FLY_API_TOKEN (masked, protected)
```

Generate token:

```bash
fly tokens create deploy -x 999999h
```

### Pipeline Workflow

1. **Quality Gates** - Format, compile, credo, tests
2. **Build** - Docker image build + caching
3. **Deploy Staging** - Automatic on main branch
4. **Deploy Production** - Manual approval required
5. **Health Verification** - Post-deployment checks
6. **Auto-Rollback** - On health check failure

---

## Performance Optimization

### Elixir VM Tuning

Set in `fly.*.toml`:

```toml
[env]
  ERL_MAX_PORTS = '65536'        # Increase max connections
  RELEASE_DISTRIBUTION = 'name'  # Enable clustering
```

### Database Connection Pool

```toml
[env]
  POOL_SIZE = '20'               # Production: 20
  DB_QUEUE_TARGET = '5000'       # Queue timeout
  DB_TIMEOUT = '30000'           # Query timeout
```

### CDN and Caching

- **Static assets**: Automatically cached by Fly.io edge
- **Phoenix LiveView**: Efficient diff-based updates
- **Database queries**: ETS caching layer

---

## Cost Optimization

### Staging Environment

- **VM**: shared-cpu-1x (2 CPUs, 4GB RAM)
- **Instances**: 1 (cost savings)
- **Database**: shared-cpu-1x, 10GB storage

**Estimated Cost**: ~$20/month

### Production Environment

- **VM**: performance (4 CPUs, 8GB RAM)
- **Instances**: 2 (high availability)
- **Database**: dedicated-cpu-2x, 50GB storage

**Estimated Cost**: ~$120/month

### Cost Reduction Tips

1. Use `shared-cpu` for staging
2. Enable auto-stop for development apps
3. Use volume snapshots for backups
4. Monitor bandwidth usage

---

## Support & Resources

### Fly.io Documentation

- Platform Docs: https://fly.io/docs
- Phoenix on Fly.io: https://fly.io/docs/elixir/
- Postgres: https://fly.io/docs/postgres/

### Prismatic Platform

- Main Docs: `CLAUDE.md`
- API Reference: `apps/prismatic_web/CLAUDE.md`
- Architecture: `docs/architecture/`

### Emergency Contacts

- **Fly.io Support**: support@fly.io
- **Platform Lead**: Set in `CLAUDE.md`

---

## Change Log

### Version 1.0.0 (2026-01-01)

- Initial production deployment guide
- Staging + Production environment setup
- Health check endpoints documentation
- GitLab CI/CD pipeline integration
- Security checklist
- Troubleshooting procedures

---

**NO MERCY, NO DOUBTS** - Execute deployments with absolute confidence and zero compromise.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
