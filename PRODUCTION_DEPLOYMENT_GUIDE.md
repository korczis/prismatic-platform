# Production Deployment Guide

**Prismatic Platform - Stripe + Redis + LLM Caching Production Deployment**

**Version**: 2.0.0
**Date**: 2026-01-27
**Author**: Deployment Commander
**Business Impact**: $50K-$500K ARR Revenue + $15K-$35K/year Cost Savings
**Platform Generation**: 18 (0.999 apex fitness)

---

## Table of Contents

1. [Overview](#overview)
2. [Prerequisites](#prerequisites)
3. [Pre-Deployment Checklist](#pre-deployment-checklist)
4. [Deployment Procedure](#deployment-procedure)
5. [Post-Deployment Verification](#post-deployment-verification)
6. [Monitoring & Maintenance](#monitoring--maintenance)
7. [Rollback Procedure](#rollback-procedure)
8. [Troubleshooting](#troubleshooting)

---

## Overview

### What's Being Deployed

This deployment package includes three major production systems:

1. **Stripe Payment Integration** - Subscription billing and revenue processing
2. **Redis Infrastructure** - High-performance caching and session management
3. **LLM Response Caching** - Cost optimization for AI operations

### Business Impact

- **Revenue Capability**: $50K-$500K ARR from subscription billing
- **Performance Improvement**: 10-100× faster response times via Redis caching
- **Cost Savings**: $15K-$35K/year reduction in LLM API costs
- **Availability**: 99.9% uptime via 2-machine high availability setup

### Deployment Strategy

- **Zero-Downtime**: Rolling deployment with health checks
- **Reversible**: Full rollback capability with database snapshots
- **Verified**: Comprehensive quality gates before deployment
- **Monitored**: Real-time health checks and performance metrics

---

## Prerequisites

### Required Tools

```bash
# 1. Fly.io CLI
curl -L https://fly.io/install.sh | sh
fly auth login

# 2. Elixir/Erlang
elixir -v  # Should be 1.19+
erl -version  # Should be OTP 27+

# 3. Git (for version control)
git --version

# 4. Node.js (for asset compilation)
node --version  # Should be 20+

# 5. PostgreSQL client (for database verification)
psql --version
```

### Required Accounts

1. **Fly.io** - Cloud hosting platform
   - Sign up: https://fly.io/app/sign-up
   - Organization: `linhbadass` (or your org)
   - Payment method added

2. **Stripe** - Payment processing
   - Sign up: https://dashboard.stripe.com/register
   - Live mode API keys obtained
   - Webhook endpoint configured

3. **LLM API Providers** (at least one required)
   - OpenAI: https://platform.openai.com/signup
   - Anthropic: https://console.anthropic.com/

### Required Secrets

Generate all secrets **before** starting deployment:

```bash
# 1. Phoenix Secret Key Base (64+ characters)
mix phx.gen.secret

# 2. LiveView Signing Salt (32+ characters)
mix phx.gen.secret 32

# 3. Stripe API Keys
# Get from: https://dashboard.stripe.com/apikeys
# - Secret Key (sk_live_...)
# - Publishable Key (pk_live_...)

# 4. Stripe Webhook Secret
# Get from: https://dashboard.stripe.com/webhooks
# - Webhook signing secret (whsec_...)

# 5. OpenAI API Key
# Get from: https://platform.openai.com/api-keys

# 6. Anthropic API Key
# Get from: https://console.anthropic.com/
```

---

## Pre-Deployment Checklist

### Critical Verifications

Use this checklist **before** running deployment:

- [ ] **Quality Gates Passed**
  ```bash
  mix compile --warnings-as-errors --force  # ✅ Zero warnings
  mix credo --strict                         # ✅ No violations
  mix test                                   # ✅ All tests passing
  MIX_ENV=test mix compile --warnings-as-errors  # ✅ Zero warnings
  MIX_ENV=prod mix compile --warnings-as-errors  # ✅ Zero warnings
  ```

- [ ] **Staging Deployed Successfully**
  ```bash
  ./scripts/deploy-staging.sh
  ./scripts/staging-health-check.sh  # ✅ All checks passing
  ```

- [ ] **Environment File Configured**
  ```bash
  cp .env.production.template .env.production
  # Fill in ALL required variables
  # Validate with: ./scripts/deploy/production/validate-env.sh
  ```

- [ ] **Database Backup Plan Ready**
  - Backup retention policy: 7 days
  - Snapshot naming: `pre-deploy-YYYYMMDD-HHMMSS`
  - Recovery tested in staging

- [ ] **Team Notified**
  - Deployment scheduled
  - Maintenance window communicated (if applicable)
  - On-call rotation staffed

- [ ] **Rollback Plan Understood**
  - Rollback script tested in staging
  - Recovery time objective (RTO): < 15 minutes
  - Recovery point objective (RPO): < 5 minutes

---

## Deployment Procedure

### Option 1: Automated Deployment (Recommended)

**One-Command Deployment**:

```bash
./scripts/deploy/production/deploy-production.sh
```

**What It Does**:
1. Validates prerequisites
2. Runs quality gates
3. Verifies staging
4. Creates database backup
5. Provisions infrastructure
6. Deploys secrets
7. Deploys database
8. Deploys Meilisearch
9. Deploys application (zero-downtime)
10. Runs smoke tests
11. Verifies LLM caching
12. Provides post-deployment summary

**Flags**:
- `--skip-secrets` - Skip secrets deployment (if already deployed)
- `--skip-redis` - Skip Redis provisioning (if already provisioned)
- `--force` - Skip confirmation prompts (use with caution)

**Example**:
```bash
# First-time deployment
./scripts/deploy/production/deploy-production.sh

# Subsequent deployments (secrets already deployed)
./scripts/deploy/production/deploy-production.sh --skip-secrets --skip-redis
```

### Option 2: Manual Step-by-Step Deployment

If you need more control, run each step manually:

#### Step 1: Pre-Flight Checks

```bash
# Verify Fly.io authentication
fly auth whoami

# Verify you're in the correct organization
fly orgs list

# Run quality gates
mix compile --warnings-as-errors --force
mix credo --strict
mix test
```

#### Step 2: Create Infrastructure

```bash
# Create apps
fly apps create prismatic-production --org linhbadass
fly apps create prismatic-db-production --org linhbadass
fly apps create prismatic-meilisearch-production --org linhbadass

# Provision Redis
fly redis create prismatic-redis-production \
  --org linhbadass \
  --region fra \
  --plan 256mb \
  --eviction-policy allkeys-lru \
  --no-replicas

# Attach Redis
fly redis attach prismatic-redis-production -a prismatic-production
```

#### Step 3: Deploy Secrets

```bash
# Deploy secrets from .env.production
./scripts/deploy/production/deploy-secrets.sh

# Verify secrets
fly secrets list -a prismatic-production
```

#### Step 4: Deploy Database

```bash
# Deploy PostgreSQL
fly deploy -a prismatic-db-production --config fly.postgres.toml

# Attach database
fly postgres attach prismatic-db-production --app prismatic-production

# Verify database
fly status -a prismatic-db-production
```

#### Step 5: Deploy Meilisearch

```bash
# Deploy Meilisearch
fly deploy -a prismatic-meilisearch-production --config fly.meilisearch.toml

# Verify Meilisearch
fly status -a prismatic-meilisearch-production
```

#### Step 6: Deploy Application

```bash
# Create database backup first
fly volumes snapshots create prismatic_production_data \
  -a prismatic-production \
  --name "pre-deploy-$(date +%Y%m%d-%H%M%S)"

# Deploy application (zero-downtime rolling deployment)
fly deploy -a prismatic-production --config fly.production.toml --strategy rolling

# Monitor deployment
fly logs -a prismatic-production
```

#### Step 7: Verify Deployment

```bash
# Run verification script
./scripts/deploy/production/verify-production.sh

# Manual verification
curl https://prismatic-prod.fly.dev/health  # Should return 200 OK
```

---

## Post-Deployment Verification

### Automated Verification

```bash
# One-time verification
./scripts/deploy/production/verify-production.sh

# Continuous monitoring (5-minute intervals)
./scripts/deploy/production/verify-production.sh --continuous
```

### Manual Verification Checklist

- [ ] **Health Endpoints**
  ```bash
  curl https://prismatic-prod.fly.dev/health  # ✅ 200 OK
  curl https://prismatic-prod.fly.dev/api/health/database  # ✅ 200 OK
  ```

- [ ] **Application Status**
  ```bash
  fly status -a prismatic-production
  # ✅ 2 machines running
  # ✅ All machines "started" status
  ```

- [ ] **Database Connection**
  ```bash
  fly ssh console -a prismatic-production \
    -C "/app/bin/prismatic rpc 'Prismatic.Repo.query!(\"SELECT 1\")'"
  # ✅ Returns result
  ```

- [ ] **Redis Connection**
  ```bash
  fly ssh console -a prismatic-production \
    -C "/app/bin/prismatic rpc 'Redix.command(:redix, [\"PING\"])'"
  # ✅ Returns {:ok, "PONG"}
  ```

- [ ] **LLM Response Caching**
  - Make same LLM request twice
  - Second request should be significantly faster (10-100×)
  - Cache hit rate should be > 0% in metrics

- [ ] **Stripe Webhook Endpoint**
  ```bash
  curl -X POST https://prismatic-prod.fly.dev/webhooks/stripe \
    -H "Content-Type: application/json" \
    -d '{"type":"test"}'
  # ✅ Returns 400 (expected - signature required)
  ```

- [ ] **Error Rate**
  ```bash
  fly logs -a prismatic-production --limit 100 | grep -i error
  # ✅ < 5% error rate
  ```

- [ ] **Response Time**
  ```bash
  for i in {1..20}; do
    curl -s -o /dev/null -w "%{time_total}\n" https://prismatic-prod.fly.dev/health
  done
  # ✅ p95 < 500ms
  ```

### Stripe Configuration

**Critical**: Configure Stripe webhooks after deployment:

1. Go to: https://dashboard.stripe.com/webhooks
2. Click "Add endpoint"
3. Enter URL: `https://prismatic-prod.fly.dev/webhooks/stripe`
4. Select events:
   - `customer.subscription.created`
   - `customer.subscription.updated`
   - `customer.subscription.deleted`
   - `invoice.payment_succeeded`
   - `invoice.payment_failed`
   - `checkout.session.completed`
5. Copy webhook signing secret (`whsec_...`)
6. Update secret:
   ```bash
   fly secrets set STRIPE_WEBHOOK_SECRET=whsec_... -a prismatic-production
   ```

7. Test webhook delivery:
   - Go to: https://dashboard.stripe.com/webhooks
   - Click your webhook
   - Click "Send test webhook"
   - Verify successful delivery (200 OK)

### Stripe Product Configuration

Configure subscription products and pricing:

1. Go to: https://dashboard.stripe.com/products
2. Create products:

   **Starter Tier**:
   - Name: "Prismatic Starter"
   - Price: $99/month or $990/year
   - Features: 10 investigations/month, basic reports, email support

   **Professional Tier**:
   - Name: "Prismatic Professional"
   - Price: $299/month or $2,990/year
   - Features: 100 investigations/month, advanced reports, API access, priority support

   **Enterprise Tier**:
   - Name: "Prismatic Enterprise"
   - Price: $999/month or $9,990/year
   - Features: Unlimited investigations, white-label, dedicated support, custom integrations

3. Note product IDs and price IDs
4. Update application configuration if needed

---

## Monitoring & Maintenance

### Continuous Monitoring

**Start automated monitoring**:

```bash
# Terminal 1: Continuous health checks (5-minute intervals)
./scripts/deploy/production/verify-production.sh --continuous

# Terminal 2: Live logs
fly logs -a prismatic-production

# Terminal 3: Metrics dashboard
fly dashboard -a prismatic-production
```

### Key Metrics to Monitor

1. **Application Health**
   - Uptime: Should be > 99.9%
   - Response time (p95): Should be < 500ms
   - Error rate: Should be < 1%
   - Request rate: Monitor for anomalies

2. **Database Performance**
   - Connection pool usage: Should be < 80%
   - Query latency: Should be < 100ms average
   - Active connections: Monitor for leaks
   - Replication lag: Should be < 1 second

3. **Redis Performance**
   - Memory usage: Should be < 85%
   - Hit rate: Should be > 60%
   - Eviction rate: Monitor for excessive evictions
   - Connection count: Should be stable

4. **LLM Caching**
   - Cache hit rate: Should be > 60% after 24 hours
   - Cost savings: Should see reduction immediately
   - Cache size: Monitor growth
   - Eviction rate: Should be stable

5. **Stripe Integration**
   - Webhook delivery rate: Should be 100%
   - Payment success rate: Should be > 95%
   - Subscription churn: Monitor trends
   - Revenue metrics: Track MRR/ARR

### Alert Thresholds

Configure alerts for these conditions:

- Error rate > 5% for 5 minutes
- Response time p95 > 1000ms for 10 minutes
- Database connection pool > 90% for 5 minutes
- Redis memory > 90% for 10 minutes
- Webhook delivery failures > 10% for 15 minutes
- Application downtime > 1 minute

### Daily Maintenance

Run these checks daily:

```bash
# 1. Health verification
./scripts/deploy/production/verify-production.sh

# 2. Check error logs
fly logs -a prismatic-production --limit 500 | grep -i error

# 3. Review metrics
fly dashboard -a prismatic-production

# 4. Check database size
fly ssh console -a prismatic-production \
  -C "/app/bin/prismatic rpc 'Prismatic.Repo.query!(\"SELECT pg_size_pretty(pg_database_size(current_database()))\")'"

# 5. Review Stripe dashboard
# Go to: https://dashboard.stripe.com/
```

### Weekly Maintenance

- Review cost savings metrics
- Analyze cache hit rates
- Review error trends
- Plan capacity adjustments
- Review security updates
- Test rollback procedure (in staging)

---

## Rollback Procedure

### When to Rollback

Rollback immediately if:

- Error rate > 10% for 5+ minutes
- Application unresponsive for 2+ minutes
- Critical functionality broken (checkout, authentication)
- Database corruption detected
- Security vulnerability discovered

### Automated Rollback

```bash
# Emergency rollback (previous version)
./scripts/deploy/production/rollback-production.sh --reason "high error rate"

# With database restoration (if needed)
./scripts/deploy/production/rollback-production.sh --reason "database corruption"
# Script will prompt for database snapshot restoration
```

### Manual Rollback

If automated rollback fails:

```bash
# 1. Get previous release version
fly releases -a prismatic-production --limit 5

# 2. Rollback to specific version
PREVIOUS_VERSION="v123"  # Replace with actual version
fly deploy -a prismatic-production \
  --image "registry.fly.io/prismatic-production:$PREVIOUS_VERSION" \
  --strategy immediate

# 3. Verify rollback
./scripts/deploy/production/verify-production.sh

# 4. Restore database (if needed)
fly volumes snapshots list prismatic_production_data -a prismatic-production
fly volumes restore prismatic_production_data \
  -a prismatic-production \
  --snapshot-id <snapshot-id>
```

### Post-Rollback Actions

1. **Verify Production Stability**
   ```bash
   ./scripts/deploy/production/verify-production.sh --continuous
   ```

2. **Notify Team**
   - Send incident report
   - Document root cause
   - Plan corrective actions

3. **Fix in Staging**
   - Reproduce issue in staging
   - Implement fix
   - Test thoroughly
   - Re-deploy to staging
   - Verify fix

4. **Plan Re-Deployment**
   - Schedule new deployment window
   - Communicate to stakeholders
   - Prepare comprehensive test plan

---

## Troubleshooting

### Common Issues

#### Issue: Deployment Fails with "Health Check Failed"

**Symptoms**:
- Deployment hangs at health check
- Machines fail to start
- "Waiting for health checks to pass" timeout

**Diagnosis**:
```bash
# Check machine logs
fly logs -a prismatic-production

# Check machine status
fly status -a prismatic-production

# SSH into machine
fly ssh console -a prismatic-production
```

**Solutions**:
1. Check that SECRET_KEY_BASE is set correctly
2. Verify DATABASE_URL is accessible
3. Check that migrations ran successfully:
   ```bash
   fly ssh console -a prismatic-production \
     -C "/app/bin/migrate"
   ```
4. Increase health check grace period in fly.production.toml

#### Issue: Database Connection Failures

**Symptoms**:
- "Unable to connect to database" errors
- Timeout errors in logs
- 500 errors on health endpoint

**Diagnosis**:
```bash
# Verify database is running
fly status -a prismatic-db-production

# Check DATABASE_URL secret
fly secrets list -a prismatic-production | grep DATABASE_URL

# Test connection manually
fly ssh console -a prismatic-production \
  -C "/app/bin/prismatic rpc 'Prismatic.Repo.query!(\"SELECT 1\")'"
```

**Solutions**:
1. Verify database is attached:
   ```bash
   fly postgres attach prismatic-db-production --app prismatic-production
   ```
2. Check connection pool configuration (POOL_SIZE env var)
3. Verify PostgreSQL is accepting connections:
   ```bash
   fly postgres connect -a prismatic-db-production
   ```

#### Issue: Redis Connection Failures

**Symptoms**:
- "Redis connection refused" in logs
- Cache operations failing
- Slow response times

**Diagnosis**:
```bash
# Check Redis status
fly redis status prismatic-redis-production

# Verify REDIS_URL secret
fly secrets list -a prismatic-production | grep REDIS_URL

# Test connection
fly ssh console -a prismatic-production \
  -C "/app/bin/prismatic rpc 'Redix.command(:redix, [\"PING\"])'"
```

**Solutions**:
1. Verify Redis is attached:
   ```bash
   fly redis attach prismatic-redis-production -a prismatic-production
   ```
2. Check Redis memory usage (may be evicting too aggressively)
3. Increase Redis plan size if needed

#### Issue: LLM Caching Not Working

**Symptoms**:
- No cache hits in metrics
- Same requests always take full time
- Cache hit rate = 0%

**Diagnosis**:
```bash
# Check if Redis is working
fly ssh console -a prismatic-production \
  -C "/app/bin/prismatic rpc 'Redix.command(:redix, [\"KEYS\", \"llm:cache:*\"])'"

# Check LLM_CACHE_ENABLED env var
fly secrets list -a prismatic-production | grep LLM_CACHE_ENABLED

# Check logs for cache operations
fly logs -a prismatic-production | grep -i "cache"
```

**Solutions**:
1. Verify LLM_CACHE_ENABLED=true
2. Check Redis connection (see above)
3. Verify cache TTL is reasonable (LLM_CACHE_TTL)
4. Check that requests are identical (cache key matching)

#### Issue: Stripe Webhooks Not Received

**Symptoms**:
- Subscription status not updating
- Payments not processing
- "Webhook delivery failed" in Stripe dashboard

**Diagnosis**:
```bash
# Check webhook endpoint is accessible
curl -X POST https://prismatic-prod.fly.dev/webhooks/stripe \
  -H "Content-Type: application/json" \
  -d '{"type":"test"}'

# Check logs for webhook errors
fly logs -a prismatic-production | grep -i stripe

# Verify STRIPE_WEBHOOK_SECRET
fly secrets list -a prismatic-production | grep STRIPE_WEBHOOK_SECRET
```

**Solutions**:
1. Verify webhook endpoint in Stripe dashboard matches production URL
2. Check STRIPE_WEBHOOK_SECRET matches Stripe dashboard
3. Verify webhook events are configured correctly
4. Test webhook delivery in Stripe dashboard
5. Check application logs for signature verification errors

#### Issue: High Error Rate After Deployment

**Symptoms**:
- Error rate > 5%
- Multiple 500 errors in logs
- Users reporting issues

**Diagnosis**:
```bash
# Check error logs
fly logs -a prismatic-production --limit 500 | grep -i error

# Check application status
fly status -a prismatic-production

# Run health checks
./scripts/deploy/production/verify-production.sh
```

**Solutions**:
1. Check for new errors introduced in deployment
2. Verify all secrets are set correctly
3. Check for migration issues
4. Consider immediate rollback if critical:
   ```bash
   ./scripts/deploy/production/rollback-production.sh --reason "high error rate"
   ```

### Emergency Contacts

**Deployment Issues**:
- Deployment Commander: (your contact info)
- Infrastructure Lead: (your contact info)
- On-Call Engineer: (your contact info)

**Service Issues**:
- Fly.io Support: https://fly.io/docs/about/support/
- Stripe Support: https://support.stripe.com/
- OpenAI Support: https://help.openai.com/
- Anthropic Support: https://support.anthropic.com/

### Escalation Path

1. **Minor Issues** (error rate < 5%, no user impact)
   - Investigate and fix within 24 hours
   - Document in incident log

2. **Moderate Issues** (error rate 5-10%, degraded performance)
   - Notify team immediately
   - Investigate within 1 hour
   - Consider rollback if no quick fix

3. **Critical Issues** (error rate > 10%, service down, data loss)
   - Page on-call engineer immediately
   - Execute rollback immediately
   - All-hands incident response
   - Post-mortem required

---

## Success Criteria

### Deployment Success

Deployment is considered successful when:

- ✅ All quality gates passed
- ✅ Application deployed without errors
- ✅ All machines running and healthy
- ✅ Health endpoints returning 200 OK
- ✅ Database connection verified
- ✅ Redis connection verified
- ✅ LLM caching operational
- ✅ Stripe webhook endpoint configured
- ✅ Zero errors in first 30 minutes
- ✅ Response time p95 < 500ms
- ✅ All smoke tests passed

### 24-Hour Success

After 24 hours in production:

- ✅ Error rate < 1%
- ✅ Uptime > 99.9%
- ✅ Response time p95 < 500ms
- ✅ Cache hit rate > 60%
- ✅ Stripe webhooks 100% delivery
- ✅ No critical incidents
- ✅ User reports positive
- ✅ Cost savings measurable

### Business Success

After 30 days in production:

- ✅ Revenue from subscriptions > $0
- ✅ LLM cost savings documented ($15K-$35K/year projected)
- ✅ Performance improvement documented (10-100× faster)
- ✅ Zero security incidents
- ✅ Customer satisfaction maintained
- ✅ Platform stability maintained

---

## Additional Resources

### Documentation

- [Fly.io Docs](https://fly.io/docs/)
- [Phoenix Deployment Guide](https://hexdocs.pm/phoenix/deployment.html)
- [Stripe Webhooks Guide](https://stripe.com/docs/webhooks)
- [Redis Best Practices](https://redis.io/topics/lru-cache)

### Scripts

- Main deployment: `./scripts/deploy/production/deploy-production.sh`
- Secrets deployment: `./scripts/deploy/production/deploy-secrets.sh`
- Verification: `./scripts/deploy/production/verify-production.sh`
- Rollback: `./scripts/deploy/production/rollback-production.sh`

### Support

- Prismatic Platform Documentation: `/CLAUDE.md`
- Session Context: `/.claude/session-context/`
- Deployment Reports: `/.claude/reports/`
- Architecture Docs: `/.claude/deliverables/`

---

**Deployment prepared by**: Deployment Commander
**Date**: 2025-11-08
**Version**: 1.0.0
**Status**: Ready for Production Deployment

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
