# Production Deployment Checklist

**Date**: _______________
**Deployed By**: _______________
**Version**: _______________

---

## Pre-Deployment (T-24 hours)

### Quality Assurance

- [ ] **All quality gates passed**
  - [ ] Compilation: Zero warnings (dev/test/prod)
  - [ ] Credo: Strict mode passed
  - [ ] Tests: All passing (650+ tests)
  - [ ] Coverage: > 80%

- [ ] **Staging environment validated**
  - [ ] Deployed successfully
  - [ ] All health checks passing
  - [ ] No errors in logs (24-hour period)
  - [ ] Performance baseline established

- [ ] **Code review completed**
  - [ ] All changes reviewed
  - [ ] Security review passed
  - [ ] Performance review passed
  - [ ] Documentation updated

### Infrastructure Preparation

- [ ] **Fly.io account verified**
  - [ ] Authenticated: `fly auth whoami`
  - [ ] Organization: `linhbadass`
  - [ ] Payment method active
  - [ ] Resource quotas sufficient

- [ ] **Environment secrets prepared**
  - [ ] `.env.production` created from template
  - [ ] SECRET_KEY_BASE generated (64+ chars)
  - [ ] LIVE_VIEW_SIGNING_SALT generated (32+ chars)
  - [ ] STRIPE_SECRET_KEY obtained (sk_live_...)
  - [ ] STRIPE_PUBLISHABLE_KEY obtained (pk_live_...)
  - [ ] STRIPE_WEBHOOK_SECRET obtained (whsec_...)
  - [ ] OPENAI_API_KEY obtained (or other LLM provider)
  - [ ] ANTHROPIC_API_KEY obtained (optional)

- [ ] **Database backup plan**
  - [ ] Backup retention: 7 days
  - [ ] Recovery tested in staging
  - [ ] Backup script verified

- [ ] **Monitoring setup**
  - [ ] Alert thresholds configured
  - [ ] On-call rotation staffed
  - [ ] Incident response plan ready

### Team Communication

- [ ] **Stakeholders notified**
  - [ ] Deployment scheduled
  - [ ] Maintenance window communicated
  - [ ] Rollback plan shared
  - [ ] Success criteria defined

- [ ] **Team prepared**
  - [ ] Deployment team briefed
  - [ ] On-call engineer identified
  - [ ] Escalation path documented
  - [ ] Communication channels ready

---

## Deployment Day (T-0)

### Pre-Flight Checks (30 minutes before)

- [ ] **Final verification**
  - [ ] Run: `mix compile --warnings-as-errors --force`
  - [ ] Run: `mix credo --strict`
  - [ ] Run: `mix test`
  - [ ] Verify staging still healthy

- [ ] **Prerequisites verified**
  - [ ] Fly CLI installed and working
  - [ ] Elixir/Mix available
  - [ ] Environment file complete
  - [ ] No blocking issues

### Infrastructure Provisioning (15 minutes)

- [ ] **Apps created**
  - [ ] `prismatic-production`
  - [ ] `prismatic-db-production`
  - [ ] `prismatic-meilisearch-production`

- [ ] **Redis provisioned**
  - [ ] Instance created: `prismatic-redis-production`
  - [ ] Plan: 256MB, eviction policy: allkeys-lru
  - [ ] Attached to application
  - [ ] Connection verified

### Secrets Deployment (5 minutes)

- [ ] **Secrets deployed**
  - [ ] Run: `./scripts/deploy/production/deploy-secrets.sh`
  - [ ] Verify: `fly secrets list -a prismatic-production`
  - [ ] All required secrets present
  - [ ] No placeholder values

### Database Deployment (10 minutes)

- [ ] **Database deployed**
  - [ ] PostgreSQL instance created
  - [ ] Attached to application
  - [ ] Connection verified
  - [ ] Migrations ready

### Application Deployment (20 minutes)

- [ ] **Pre-deployment backup**
  - [ ] Database snapshot created
  - [ ] Snapshot name documented
  - [ ] Verification snapshot list

- [ ] **Application deployed**
  - [ ] Run: `fly deploy -a prismatic-production --config fly.production.toml`
  - [ ] Deployment strategy: rolling
  - [ ] No errors during deployment
  - [ ] Health checks passing

### Post-Deployment Verification (15 minutes)

- [ ] **Health checks**
  - [ ] `/health` endpoint: 200 OK
  - [ ] `/api/health/database` endpoint: 200 OK
  - [ ] Application status: 2 machines running
  - [ ] Database connection verified
  - [ ] Redis connection verified

- [ ] **Smoke tests**
  - [ ] Run: `./scripts/deploy/production/verify-production.sh`
  - [ ] All tests passed
  - [ ] Error rate < 1%
  - [ ] Response time p95 < 500ms

- [ ] **LLM caching verification**
  - [ ] First request (cache miss): timing recorded
  - [ ] Second request (cache hit): significantly faster
  - [ ] Cache hit rate > 0%
  - [ ] Redis keys present: `llm:cache:*`

- [ ] **Stripe webhook configuration**
  - [ ] Endpoint configured: `https://prismatic-prod.fly.dev/webhooks/stripe`
  - [ ] Events selected (subscription.*, invoice.*)
  - [ ] Webhook secret updated in Fly.io
  - [ ] Test webhook sent and received

---

## Post-Deployment (First Hour)

### Monitoring (Continuous)

- [ ] **Active monitoring started**
  - [ ] Run: `./scripts/deploy/production/verify-production.sh --continuous`
  - [ ] Live logs: `fly logs -a prismatic-production`
  - [ ] Metrics dashboard: `fly dashboard -a prismatic-production`

- [ ] **Metrics tracked**
  - [ ] Error rate: < 1%
  - [ ] Response time p95: < 500ms
  - [ ] Database connections: < 80% pool
  - [ ] Redis memory: < 85%
  - [ ] Cache hit rate: > 0% (increasing)

### Issues Tracking

- [ ] **No critical errors**
  - [ ] Error logs reviewed
  - [ ] No 500 errors
  - [ ] No database errors
  - [ ] No Redis errors

- [ ] **Performance acceptable**
  - [ ] Response times normal
  - [ ] No timeouts
  - [ ] No bottlenecks identified

- [ ] **User experience positive**
  - [ ] No user-reported issues
  - [ ] Checkout flow working
  - [ ] Authentication working
  - [ ] All features functional

---

## Post-Deployment (First 24 Hours)

### Daily Checks

- [ ] **Morning check** (8:00 AM)
  - [ ] Run verification script
  - [ ] Review overnight logs
  - [ ] Check error rate
  - [ ] Verify no alerts fired

- [ ] **Afternoon check** (2:00 PM)
  - [ ] Run verification script
  - [ ] Review metrics
  - [ ] Check cache hit rate
  - [ ] Verify Stripe webhooks

- [ ] **Evening check** (8:00 PM)
  - [ ] Run verification script
  - [ ] Review error logs
  - [ ] Check performance trends
  - [ ] Prepare next-day plan

### Business Metrics

- [ ] **Revenue tracking**
  - [ ] Stripe dashboard checked
  - [ ] Subscriptions created: count _____
  - [ ] Revenue generated: $______
  - [ ] Webhook delivery: 100%

- [ ] **Cost savings**
  - [ ] LLM cache hit rate: _____%
  - [ ] Estimated savings: $______/day
  - [ ] Redis performance: ____× faster
  - [ ] Cost tracking enabled

### Documentation

- [ ] **Deployment documented**
  - [ ] Deployment time logged
  - [ ] Issues encountered documented
  - [ ] Resolutions documented
  - [ ] Lessons learned captured

- [ ] **Post-deployment report**
  - [ ] Summary written
  - [ ] Metrics included
  - [ ] Recommendations made
  - [ ] Shared with team

---

## Rollback Criteria

**Rollback immediately if ANY of these occur:**

- [ ] Error rate > 10% for 5+ minutes
- [ ] Application unresponsive for 2+ minutes
- [ ] Critical functionality broken (checkout, auth)
- [ ] Database corruption detected
- [ ] Security vulnerability discovered
- [ ] Data loss or corruption
- [ ] Severe performance degradation
- [ ] Customer-facing critical bugs

**Rollback Procedure:**

```bash
./scripts/deploy/production/rollback-production.sh --reason "YOUR REASON HERE"
```

---

## Success Criteria

### Immediate Success (First Hour)

- [ ] All health checks passing
- [ ] Error rate < 1%
- [ ] Response time p95 < 500ms
- [ ] All machines running
- [ ] Database accessible
- [ ] Redis accessible
- [ ] LLM caching working
- [ ] Stripe webhook configured

### 24-Hour Success

- [ ] Uptime > 99.9%
- [ ] Error rate < 1%
- [ ] Response time p95 < 500ms
- [ ] Cache hit rate > 60%
- [ ] Stripe webhooks 100% delivery
- [ ] No critical incidents
- [ ] User satisfaction maintained

### 30-Day Success

- [ ] Revenue from subscriptions > $0
- [ ] LLM cost savings documented
- [ ] Performance improvement documented
- [ ] Zero security incidents
- [ ] Platform stability maintained
- [ ] Business metrics positive

---

## Sign-Off

### Deployment Team

**Deployed By**: _________________________
**Date/Time**: _________________________
**Version**: _________________________

**Verified By**: _________________________
**Date/Time**: _________________________

**Approved By**: _________________________
**Date/Time**: _________________________

### Post-Deployment Review

**24-Hour Review By**: _________________________
**Date/Time**: _________________________
**Status**: ⬜ Success  ⬜ Partial Success  ⬜ Rollback Required

**7-Day Review By**: _________________________
**Date/Time**: _________________________
**Status**: ⬜ Success  ⬜ Partial Success  ⬜ Issues Detected

**30-Day Review By**: _________________________
**Date/Time**: _________________________
**Status**: ⬜ Success  ⬜ Partial Success  ⬜ Needs Improvement

---

## Notes

**Deployment Notes**:
_____________________________________________________________________________
_____________________________________________________________________________
_____________________________________________________________________________

**Issues Encountered**:
_____________________________________________________________________________
_____________________________________________________________________________
_____________________________________________________________________________

**Resolutions**:
_____________________________________________________________________________
_____________________________________________________________________________
_____________________________________________________________________________

**Recommendations**:
_____________________________________________________________________________
_____________________________________________________________________________
_____________________________________________________________________________

---

**Checklist Version**: 1.0.0
**Last Updated**: 2025-11-08
**Prepared By**: Deployment Commander

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
