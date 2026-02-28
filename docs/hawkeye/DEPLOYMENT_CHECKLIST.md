# HAWKEYE Beta Deployment Checklist

**Target**: Production deployment of HAWKEYE MVP v1.0 with 3 beta customers
**Date**: 2025-12-17
**Status**: Ready for deployment

---

## ✅ Pre-Deployment Verification

### Code Readiness
- [x] Visitor intelligence module compiles without warnings
- [x] All tests pass (`mix test apps/prismatic_visitor_intelligence`)
- [x] Credo validation passes (`mix credo --strict`)
- [x] Database migrations created and tested
- [x] Customer management module implemented
- [x] API authentication and rate limiting ready
- [x] Monitoring and alerting configured

### Infrastructure
- [x] PostgreSQL database available in production
- [ ] Run database migrations in production
- [ ] Verify database indexes created
- [ ] Redis cache configured (for rate limiting)
- [ ] Environment variables set:
  - [ ] `DATABASE_URL`
  - [ ] `SECRET_KEY_BASE`
  - [ ] `PHX_HOST` (prismatic-prod.fly.dev)
  - [ ] `APP_URL` (https://prismatic-prod.fly.dev)

---

## 🚀 Deployment Steps

### Step 1: Database Setup
```bash
# SSH into production
fly ssh console -a prismatic

# Run migrations
./bin/prismatic eval "Ecto.Migrator.run(Prismatic.Repo, :up, all: true)"

# Verify tables created
./bin/prismatic eval "Prismatic.Repo.query!(\"SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename LIKE 'visitor_%'\")"
./bin/prismatic eval "Prismatic.Repo.query!(\"SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename LIKE 'hawkeye_%'\")"
```

### Step 2: Deploy Application
```bash
# Deploy to Fly.io
fly deploy --remote-only

# Verify deployment
fly status

# Check logs
fly logs --tail
```

### Step 3: Create Beta Customers
```bash
# SSH into production
fly ssh console -a prismatic

# Run setup script
./bin/prismatic eval "Code.eval_file(\"scripts/setup_hawkeye_beta.exs\")"

# Save credentials securely!
```

### Step 4: Verify Endpoints
```bash
# Health check
curl https://prismatic-prod.fly.dev/api/hawkeye/health

# Test with beta credentials (replace with actual)
curl -X GET "https://prismatic-prod.fly.dev/api/hawkeye/sessions" \
  -H "X-API-Key: YOUR_API_KEY" \
  -H "X-API-Secret: YOUR_API_SECRET"
```

### Step 5: Test Beacon.js
1. Update test website with beta credentials
2. Host test website (or use local file)
3. Visit test website
4. Verify in browser console: `window.hawkeye !== undefined`
5. Check dashboard for session appearance

### Step 6: Enable Monitoring
```bash
# Start monitoring service
fly ssh console -a prismatic
./bin/prismatic eval "PrismaticVisitorIntelligence.Monitoring.start_link()"

# Check monitoring status
./bin/prismatic eval "PrismaticVisitorIntelligence.Monitoring.get_status()"
```

---

## 📊 Beta Customer Onboarding

### Customer 1: TechStartup Demo (Starter Tier)
- [ ] Credentials generated and saved
- [ ] API key: `hk_...` (starts with hk_)
- [ ] Integration guide sent
- [ ] Test beacon installation
- [ ] Verify data flow
- [ ] Dashboard access confirmed

### Customer 2: SaaS Company Beta (Growth Tier)
- [ ] Credentials generated and saved
- [ ] API key: `hk_...` (starts with hk_)
- [ ] Integration guide sent
- [ ] Test beacon installation
- [ ] Verify enrichment working
- [ ] Dashboard access confirmed

### Customer 3: Enterprise Corp Test (Enterprise Tier)
- [ ] Credentials generated and saved
- [ ] API key: `hk_...` (starts with hk_)
- [ ] Integration guide sent
- [ ] Test beacon installation
- [ ] Verify all features enabled
- [ ] Dashboard access confirmed
- [ ] Webhook configuration (if requested)

---

## 🔍 Post-Deployment Verification

### Functional Testing
- [ ] Beacon.js loads without errors
- [ ] Sessions tracked in real-time
- [ ] Events captured correctly
- [ ] Enrichment processing (Growth/Enterprise)
- [ ] Dashboard displays data
- [ ] API endpoints responding
- [ ] Rate limiting enforced
- [ ] Export functionality works

### Performance Testing
- [ ] Page load time < 100ms for beacon
- [ ] API response time < 200ms (P95)
- [ ] Enrichment completes < 30s
- [ ] Dashboard loads < 2s
- [ ] No memory leaks detected
- [ ] CPU usage normal

### Security Verification
- [ ] API authentication required
- [ ] Rate limits enforced
- [ ] CORS configured correctly
- [ ] SQL injection protected
- [ ] XSS protection enabled
- [ ] API secrets hashed
- [ ] HTTPS enforced

---

## 📈 Monitoring Setup

### Metrics to Track
- [ ] Total sessions per hour
- [ ] API request rate
- [ ] Error rate (target < 1%)
- [ ] Enrichment success rate (target > 80%)
- [ ] P95 latency (target < 500ms)
- [ ] Rate limit hits
- [ ] Database connection pool usage

### Alerting Rules
- [ ] API error rate > 5%
- [ ] Enrichment failure rate > 20%
- [ ] P95 latency > 500ms
- [ ] Rate limit exceeded > 100/hour
- [ ] Database connection exhausted
- [ ] Disk space < 10%

### Dashboard Links
- Production: https://prismatic-prod.fly.dev/hawkeye
- Monitoring: https://prismatic-prod.fly.dev/hawkeye/monitoring
- Fly.io Dashboard: https://fly.io/apps/prismatic

---

## 📚 Documentation Delivered

### For Beta Customers
- [x] Integration Guide: `docs/hawkeye/BETA_INTEGRATION_GUIDE.md`
- [x] API Documentation: `docs/hawkeye/API_DOCUMENTATION.md`
- [ ] Video walkthrough (optional)
- [ ] Slack channel invite sent

### For Operations Team
- [x] Deployment checklist (this document)
- [x] Monitoring setup: `lib/prismatic_visitor_intelligence/monitoring.ex`
- [ ] Runbook for common issues
- [ ] Escalation procedures

---

## 🆘 Support Channels

### Beta Customer Support
- **Email**: hawkeye-beta@prismatic.ai
- **Slack**: #hawkeye-beta channel
- **Response SLA**: < 4 hours during business hours

### Internal Escalation
1. **Level 1**: On-call engineer
2. **Level 2**: HAWKEYE team lead
3. **Level 3**: Platform architect

### Emergency Contacts
- **PagerDuty**: [Configure in production]
- **Slack Alert**: #hawkeye-alerts
- **Email Alert**: hawkeye-alerts@prismatic.ai

---

## ⏰ Beta Period Timeline

### Week 1 (Days 1-7)
- Deploy to production
- Onboard 3 beta customers
- Daily monitoring and bug fixes
- Gather initial feedback

### Week 2-4 (Days 8-30)
- Weekly check-ins with customers
- Performance optimization
- Feature refinements
- Documentation improvements

### Week 5-8 (Days 31-60)
- Bi-weekly check-ins
- Prepare for GA release
- Scale testing
- Security audit

### Week 9-12 (Days 61-90)
- Monthly check-ins
- GA release preparation
- Migration plan for beta → production
- Success metrics evaluation

---

## 📊 Success Criteria

### Technical Metrics
- [ ] 99.9% uptime achieved
- [ ] < 1% error rate maintained
- [ ] P95 latency < 500ms
- [ ] Zero data loss incidents
- [ ] Zero security breaches

### Business Metrics
- [ ] 3 beta customers successfully onboarded
- [ ] > 10,000 sessions tracked per customer
- [ ] > 80% enrichment success rate
- [ ] Customer satisfaction score > 4/5
- [ ] At least 1 customer converts to paid

### Feedback Goals
- [ ] 10+ feature requests collected
- [ ] 5+ bug reports resolved
- [ ] 3+ testimonials received
- [ ] 1+ case study drafted

---

## 🚨 Rollback Plan

If critical issues occur:

1. **Immediate Actions**
   ```bash
   # Disable beacon endpoint
   fly secrets set HAWKEYE_ENABLED=false

   # Or scale down to 0
   fly scale count 0
   ```

2. **Database Rollback**
   ```bash
   # Rollback migrations if needed
   ./bin/prismatic eval "Ecto.Migrator.run(Prismatic.Repo, :down, to: 20251216230000)"
   ```

3. **Communication**
   - Notify beta customers immediately
   - Post status update
   - Schedule recovery timeline

4. **Recovery**
   - Fix identified issues
   - Test thoroughly in staging
   - Coordinate redeployment

---

## ✅ Sign-Off

### Deployment Approved By:
- [ ] Engineering Lead: _________________
- [ ] Product Manager: _________________
- [ ] QA Lead: _________________
- [ ] DevOps: _________________

### Deployment Executed By:
- **Name**: _________________
- **Date**: _________________
- **Time**: _________________

### Post-Deployment Verified By:
- **Name**: _________________
- **Date**: _________________
- **Time**: _________________

---

**Notes**:
- Keep this document updated during deployment
- Log any issues or deviations
- Save all beta customer credentials securely
- Monitor closely for first 48 hours

---

*HAWKEYE Beta Deployment Checklist v1.0 - Enterprise-Grade Production Deployment*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
