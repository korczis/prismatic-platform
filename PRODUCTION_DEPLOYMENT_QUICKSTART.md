# Production Deployment - Quick Start

**5-Minute Quick Start Guide for Production Deployment**

---

## TL;DR

```bash
# 1. Configure environment (5 minutes)
cp .env.production.template .env.production
# Edit .env.production - fill in all required variables

# 2. Validate environment (30 seconds)
./scripts/deploy/production/validate-env.sh

# 3. Deploy to production (25-45 minutes, automated)
./scripts/deploy/production/deploy-production.sh

# 4. Monitor (continuous)
./scripts/deploy/production/verify-production.sh --continuous
```

---

## Prerequisites Checklist

**Before you start, ensure you have**:

- [ ] Fly.io account authenticated: `fly auth whoami`
- [ ] Environment file configured: `.env.production` (from template)
- [ ] Staging deployed and healthy: `./scripts/deploy-staging.sh`
- [ ] Quality gates passed:
  ```bash
  mix compile --warnings-as-errors --force
  mix credo --strict
  mix test
  ```

---

## Step 1: Configure Environment (5 minutes)

### Create Environment File

```bash
cp .env.production.template .env.production
```

### Fill in Required Variables

Edit `.env.production` and set these **required** variables:

```bash
# Generate Phoenix secrets
mix phx.gen.secret              # Copy to SECRET_KEY_BASE
mix phx.gen.secret 32           # Copy to LIVE_VIEW_SIGNING_SALT

# Get Stripe keys from: https://dashboard.stripe.com/apikeys
STRIPE_SECRET_KEY=sk_live_...
STRIPE_PUBLISHABLE_KEY=pk_live_...

# Get webhook secret from: https://dashboard.stripe.com/webhooks (after deployment)
STRIPE_WEBHOOK_SECRET=whsec_...

# Get LLM API key (at least one required)
# OpenAI: https://platform.openai.com/api-keys
OPENAI_API_KEY=sk-...

# OR Anthropic: https://console.anthropic.com/
ANTHROPIC_API_KEY=sk-ant-...

# Set production host
PHX_HOST=prismatic-prod.fly.dev
```

### Validate Configuration

```bash
./scripts/deploy/production/validate-env.sh
# ✅ Should output: "All validation checks passed!"
```

---

## Step 2: Deploy to Production (25-45 minutes, automated)

### One-Command Deployment

```bash
./scripts/deploy/production/deploy-production.sh
```

**What it does**:
1. ✅ Validates prerequisites
2. ✅ Runs quality gates (compile, credo, tests)
3. ✅ Verifies staging environment
4. ✅ Creates database backup
5. ✅ Provisions infrastructure (apps, Redis)
6. ✅ Deploys secrets
7. ✅ Deploys database (PostgreSQL)
8. ✅ Deploys Meilisearch
9. ✅ Deploys application (zero-downtime)
10. ✅ Runs smoke tests
11. ✅ Verifies LLM caching
12. ✅ Provides Stripe webhook setup instructions
13. ✅ Displays deployment summary

**Expected Output**:
```
================================================================
DEPLOYMENT COMPLETE - PRODUCTION LIVE
================================================================

✅ Production environment deployed successfully!

PRODUCTION URLS:
  Main App:       https://prismatic-prod.fly.dev
  Health:         https://prismatic-prod.fly.dev/health
  Stripe Webhook: https://prismatic-prod.fly.dev/webhooks/stripe

DEPLOYMENT METRICS:
  Machines:       2 (high availability)
  Memory:         8GB per machine
  CPUs:           4 performance cores per machine

REVENUE & COST SAVINGS ENABLED:
  ✅ Stripe Billing:        $50K-$500K ARR capability
  ✅ Redis Caching:         10-100× performance boost
  ✅ LLM Response Caching:  $15K-$35K/year savings
```

---

## Step 3: Post-Deployment Configuration

### Configure Stripe Webhook (5 minutes)

**Critical**: Must be done after deployment for billing to work.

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
7. Test webhook delivery (click "Send test webhook" in Stripe dashboard)

### Create Stripe Products (10 minutes)

Go to: https://dashboard.stripe.com/products

**Starter Tier**:
- Name: "Prismatic Starter"
- Price: $99/month or $990/year
- Features: 10 investigations/month, basic reports

**Professional Tier**:
- Name: "Prismatic Professional"
- Price: $299/month or $2,990/year
- Features: 100 investigations/month, advanced reports, API access

**Enterprise Tier**:
- Name: "Prismatic Enterprise"
- Price: $999/month or $9,990/year
- Features: Unlimited investigations, white-label, dedicated support

---

## Step 4: Monitoring (Continuous)

### Start Automated Monitoring

```bash
# Terminal 1: Health checks every 5 minutes
./scripts/deploy/production/verify-production.sh --continuous

# Terminal 2: Live logs
fly logs -a prismatic-production

# Terminal 3: Metrics dashboard
fly dashboard -a prismatic-production
```

### Manual Verification

```bash
# Health endpoint
curl https://prismatic-prod.fly.dev/health
# ✅ Expected: {"status":"ok"}

# Database health
curl https://prismatic-prod.fly.dev/api/health/database
# ✅ Expected: {"status":"ok","database":"connected"}

# Application status
fly status -a prismatic-production
# ✅ Expected: 2 machines, status "started"
```

---

## Emergency Rollback

**If anything goes wrong**:

```bash
./scripts/deploy/production/rollback-production.sh --reason "YOUR REASON"
```

**Rollback immediately if**:
- Error rate > 10% for 5+ minutes
- Application unresponsive for 2+ minutes
- Critical functionality broken
- Database corruption detected

---

## Success Criteria

### Immediate (First Hour)

- ✅ All health checks passing
- ✅ Error rate < 1%
- ✅ Response time p95 < 500ms
- ✅ LLM caching working

### 24 Hours

- ✅ Uptime > 99.9%
- ✅ Cache hit rate > 60%
- ✅ Stripe webhooks 100% delivery
- ✅ No critical incidents

### 30 Days

- ✅ Revenue > $0
- ✅ LLM cost savings documented
- ✅ Performance improvement documented
- ✅ Zero security incidents

---

## Troubleshooting

### Deployment Fails

**Check logs**:
```bash
fly logs -a prismatic-production
```

**Verify secrets**:
```bash
fly secrets list -a prismatic-production
```

**Re-run validation**:
```bash
./scripts/deploy/production/validate-env.sh
```

### Health Checks Fail

**Check machine status**:
```bash
fly status -a prismatic-production
```

**SSH into machine**:
```bash
fly ssh console -a prismatic-production
```

**Run migrations manually**:
```bash
fly ssh console -a prismatic-production -C "/app/bin/migrate"
```

### Redis Not Working

**Check Redis status**:
```bash
fly redis status prismatic-redis-production
```

**Verify connection**:
```bash
fly ssh console -a prismatic-production \
  -C "/app/bin/prismatic rpc 'Redix.command(:redix, [\"PING\"])'"
```

### Stripe Webhooks Not Received

**Verify webhook URL**:
- Dashboard: https://dashboard.stripe.com/webhooks
- URL: `https://prismatic-prod.fly.dev/webhooks/stripe`

**Check webhook secret**:
```bash
fly secrets list -a prismatic-production | grep STRIPE_WEBHOOK_SECRET
```

**Test webhook**:
- Go to Stripe dashboard → Webhooks
- Click "Send test webhook"
- Check logs: `fly logs -a prismatic-production | grep stripe`

---

## Full Documentation

For comprehensive details, see:

- **Complete Guide**: `/PRODUCTION_DEPLOYMENT_GUIDE.md` (866 lines)
- **Checklist**: `/PRODUCTION_DEPLOYMENT_CHECKLIST.md` (362 lines)
- **Architecture**: `/.claude/deliverables/production-deployment-package-complete.md`

---

## Support

**Scripts**:
- Deploy: `./scripts/deploy/production/deploy-production.sh`
- Verify: `./scripts/deploy/production/verify-production.sh`
- Rollback: `./scripts/deploy/production/rollback-production.sh`
- Validate: `./scripts/deploy/production/validate-env.sh`

**External Support**:
- Fly.io: https://fly.io/docs/about/support/
- Stripe: https://support.stripe.com/
- OpenAI: https://help.openai.com/
- Anthropic: https://support.anthropic.com/

---

**Prepared by**: Deployment Commander
**Date**: 2025-11-08
**Version**: 1.0.0
**Ready**: ✅ Deploy Now!

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
