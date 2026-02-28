# Production Rollback Runbook

**Version:** 1.0.0
**Last Updated:** 2025-11-08
**Owner:** Operations Team
**Review Cycle:** Monthly

---

## Table of Contents

1. [Overview](#overview)
2. [Emergency Contacts](#emergency-contacts)
3. [Decision Matrix](#decision-matrix)
4. [Rollback Procedures](#rollback-procedures)
5. [Validation Checklist](#validation-checklist)
6. [Post-Rollback Actions](#post-rollback-actions)
7. [Troubleshooting](#troubleshooting)

---

## Overview

### Purpose

This runbook provides step-by-step procedures for rolling back production deployments when issues are detected. All procedures are designed for sub-10-minute Recovery Time Objective (RTO).

### Success Criteria

- ✅ Rollback completed in < 10 minutes
- ✅ All health checks pass post-rollback
- ✅ Zero data loss
- ✅ Service availability maintained
- ✅ State preserved and verified

### When to Rollback

**IMMEDIATE ROLLBACK** if any of these conditions:
- 🔴 Application crash loop (>3 crashes in 5 minutes)
- 🔴 Critical functionality broken (auth, payments, core features)
- 🔴 Database corruption detected
- 🔴 Security vulnerability actively exploited
- 🔴 Error rate > 10%

**CONSIDER ROLLBACK** if:
- 🟠 Performance degradation > 50%
- 🟠 Error rate 5-10%
- 🟠 Memory leak detected
- 🟠 Integration failures with critical services

**MONITOR** if:
- 🟡 Minor bugs affecting < 1% users
- 🟡 Performance degradation < 20%
- 🟡 Error rate 1-5%

---

## Emergency Contacts

### On-Call Rotation

| Role | Primary | Secondary | Slack Channel |
|------|---------|-----------|---------------|
| **Engineering Lead** | @tech-lead | @senior-eng | #engineering-oncall |
| **Operations Manager** | @ops-manager | @ops-lead | #ops-incidents |
| **Database Admin** | @dba-primary | @dba-secondary | #database-oncall |
| **Product Owner** | @product-owner | @product-manager | #product-incidents |

### Escalation Path

1. **L1 Response** (0-5 min) - On-call engineer
2. **L2 Escalation** (5-15 min) - Engineering lead
3. **L3 Escalation** (15-30 min) - CTO + Operations Manager
4. **Executive** (30+ min) - CEO (if customer-impacting)

### Communication Channels

- **Incident Command:** #incident-command
- **Status Updates:** #status-updates
- **Customer Comms:** #customer-success
- **PagerDuty:** High-Severity Incident Alert

---

## Decision Matrix

### Rollback Decision Tree

```
Deployment Issue Detected
│
├─ Critical Impact? (Red Zone)
│  ├─ YES → IMMEDIATE ROLLBACK
│  │        No approval needed
│  │        Execute: Emergency Rollback Script
│  │
│  └─ NO → Assess Severity
│     │
│     ├─ High Impact? (Orange Zone)
│     │  ├─ YES → Engineering Lead Approval Required
│     │  │        Timeline: 5 minutes
│     │  │        Execute: Rollback with notification
│     │  │
│     │  └─ NO → Medium Impact? (Yellow Zone)
│     │     ├─ YES → Product Owner Approval Required
│     │     │        Timeline: 15 minutes
│     │     │        Consider: Forward fix vs rollback
│     │     │
│     │     └─ NO → Low Impact (Green Zone)
│     │        Monitor and schedule fix
│     │        No rollback needed
```

### Impact Assessment

| Severity | Error Rate | Users Affected | Response Time | Decision Authority |
|----------|-----------|----------------|---------------|-------------------|
| **Critical** | >10% | >50% | Immediate | Any engineer |
| **High** | 5-10% | 10-50% | <5 min | Engineering Lead |
| **Medium** | 1-5% | 1-10% | <15 min | Product Owner |
| **Low** | <1% | <1% | <1 hour | Team consensus |

---

## Rollback Procedures

### Pre-Rollback Checklist

**⏱️ Target Time: 2 minutes**

- [ ] **Incident declared** - Created in PagerDuty
- [ ] **Impact assessed** - Using Decision Matrix above
- [ ] **Approvals obtained** - Per severity level
- [ ] **Communication sent** - #incident-command notified
- [ ] **State snapshot** - Current version documented
- [ ] **Health baseline** - Pre-rollback metrics captured

### Procedure 1: Bad Deployment Rollback

**⏱️ Target Time: 5 minutes**

**Scenario:** Broken code deployed to production

**Steps:**

1. **Identify Target Version** (30 seconds)
   ```bash
   # Get current version
   curl https://prismatic-prod.fly.dev/api/version

   # Get last known good version
   mix run -e "IO.puts(PrismaticWeb.Deploy.get_current_version())"
   ```

2. **Execute Emergency Rollback** (2 minutes)
   ```bash
   # Automated rollback script
   ./scripts/rollback/emergency-rollback.sh bad_deployment \
     --target-version <LAST_GOOD_VERSION> \
     --force

   # Or manual Fly.io rollback
   fly releases --app prismatic
   fly releases rollback <VERSION> --app prismatic
   ```

3. **Verify Deployment** (1 minute)
   ```bash
   # Check application status
   fly status --app prismatic

   # Verify health endpoint
   curl https://prismatic-prod.fly.dev/health
   ```

4. **Run Health Checks** (1 minute)
   ```bash
   # Comprehensive health validation
   mix run -e "PrismaticWeb.Health.check_all_components() |> IO.inspect()"
   ```

5. **Verify State Preservation** (30 seconds)
   ```bash
   # Check critical data integrity
   mix run -e "Prismatic.Rollback.StateSnapshot.verify_post_rollback()"
   ```

**Success Criteria:**
- ✅ Previous version deployed
- ✅ Health checks pass
- ✅ Error rate < 1%
- ✅ Response time normal

### Procedure 2: Database Migration Rollback

**⏱️ Target Time: 3 minutes**

**Scenario:** Failed or problematic database migration

**Steps:**

1. **Assess Migration State** (30 seconds)
   ```bash
   # Check migration status
   mix ecto.migrations

   # Identify last migration
   psql $DATABASE_URL -c "SELECT * FROM schema_migrations ORDER BY version DESC LIMIT 5;"
   ```

2. **Create Database Backup** (1 minute)
   ```bash
   # Quick snapshot (Fly.io)
   fly volumes snapshots create <VOLUME_ID> --app prismatic

   # Or manual backup
   pg_dump $DATABASE_URL > backup_$(date +%Y%m%d_%H%M%S).sql
   ```

3. **Execute Migration Rollback** (1 minute)
   ```bash
   # Rollback last migration
   mix ecto.rollback --step 1

   # Or specific migration
   mix ecto.rollback --to <MIGRATION_VERSION>
   ```

4. **Verify Schema Integrity** (30 seconds)
   ```bash
   # Check foreign keys
   psql $DATABASE_URL -c "SELECT * FROM information_schema.table_constraints WHERE constraint_type='FOREIGN KEY';"

   # Verify critical tables
   psql $DATABASE_URL -c "SELECT COUNT(*) FROM deployments;"
   ```

5. **Run Application Tests** (30 seconds)
   ```bash
   # Critical path tests
   mix test test/critical_path_test.exs --max-failures 1
   ```

**Success Criteria:**
- ✅ Schema rolled back successfully
- ✅ Foreign keys intact
- ✅ All data preserved
- ✅ Application functional

### Procedure 3: Configuration Rollback

**⏱️ Target Time: 2 minutes**

**Scenario:** Invalid configuration causing issues

**Steps:**

1. **Backup Current Config** (15 seconds)
   ```bash
   # Save current environment
   fly secrets list --app prismatic > secrets_backup_$(date +%Y%m%d_%H%M%S).txt

   # Backup .env if applicable
   cp .env .env.backup.$(date +%Y%m%d_%H%M%S)
   ```

2. **Restore Previous Config** (1 minute)
   ```bash
   # Restore from version control
   git checkout HEAD~1 -- .env

   # Or restore Fly.io secrets
   fly secrets import --app prismatic < secrets_previous.txt
   ```

3. **Restart Application** (30 seconds)
   ```bash
   # Restart to load new config
   fly apps restart prismatic
   ```

4. **Verify Services** (15 seconds)
   ```bash
   # Check external service connections
   mix run -e "PrismaticWeb.Health.check_external_services()"
   ```

**Success Criteria:**
- ✅ Valid configuration restored
- ✅ Services reconnected
- ✅ No config drift

### Procedure 4: Hot Code Reload Failure Recovery

**⏱️ Target Time: 1 minute**

**Scenario:** Failed hot-swap with process crashes

**Steps:**

1. **Identify Crashed Processes** (15 seconds)
   ```bash
   # Check for crashes
   fly logs --app prismatic | grep -i "crash\|error" | tail -20
   ```

2. **Execute Clean Restart** (30 seconds)
   ```bash
   # Clean application restart
   ./scripts/rollback/emergency-rollback.sh hot_code_failure --force
   ```

3. **Verify Process States** (15 seconds)
   ```bash
   # Check supervisor tree
   mix run -e ":observer.start()"  # In local IEx

   # Or check remotely
   fly ssh console --app prismatic -C "bin/prismatic remote"
   ```

**Success Criteria:**
- ✅ All processes running
- ✅ No crash loops
- ✅ Supervisor tree healthy

---

## Validation Checklist

### Post-Rollback Validation

**⏱️ Target Time: 2 minutes**

Complete ALL checks before declaring rollback successful:

#### Critical Services (60 seconds)

- [ ] **Database** - Connection successful, queries working
  ```bash
  psql $DATABASE_URL -c "SELECT 1;"
  ```

- [ ] **Cache** - ETS/Redis responding
  ```bash
  mix run -e "PrismaticWeb.Health.check_cache()"
  ```

- [ ] **Health Endpoint** - /health returns 200 OK
  ```bash
  curl -f https://prismatic-prod.fly.dev/health
  ```

#### Application Functionality (30 seconds)

- [ ] **Authentication** - Login working
- [ ] **API Endpoints** - Critical endpoints responding
- [ ] **Background Jobs** - Processing normally
- [ ] **WebSocket** - LiveView connections stable

#### Performance Metrics (30 seconds)

- [ ] **Response Time** - P99 < 500ms
- [ ] **Error Rate** - < 1%
- [ ] **CPU Usage** - < 70%
- [ ] **Memory Usage** - < 80%

#### Data Integrity (30 seconds)

- [ ] **State Verification** - Critical data preserved
- [ ] **Foreign Keys** - All constraints intact
- [ ] **Audit Log** - Rollback event recorded

### Health Check Commands

```bash
# All-in-one health validation
mix run -e "
  health = PrismaticWeb.Health.check_all_components()
  IO.inspect(health, label: 'Health Check')

  if health.overall == 'healthy' do
    IO.puts('\n✅ All systems healthy')
    System.halt(0)
  else
    IO.puts('\n❌ Health check failed')
    System.halt(1)
  end
"

# Quick smoke test
curl -f https://prismatic-prod.fly.dev/health && \
curl -f https://prismatic-prod.fly.dev/api/version && \
echo "✅ Smoke test passed"
```

---

## Post-Rollback Actions

### Immediate Actions (0-30 minutes)

1. **Declare Incident Resolved** (1 minute)
   - Update PagerDuty incident
   - Notify #incident-command
   - Update status page

2. **Document Rollback** (5 minutes)
   - Record in rollback log
   - Capture metrics before/after
   - Screenshot evidence

3. **Customer Communication** (10 minutes)
   - Status page update
   - Email to affected customers
   - Social media update (if needed)

4. **Enhanced Monitoring** (ongoing)
   - Watch error rates for 1 hour
   - Monitor performance metrics
   - Alert on any anomalies

### Short-Term Actions (1-24 hours)

1. **Root Cause Analysis** (2 hours)
   - Identify what went wrong
   - Why didn't testing catch it?
   - Document findings

2. **Incident Report** (4 hours)
   - Timeline of events
   - Impact assessment
   - Lessons learned
   - Action items

3. **Fix Planning** (8 hours)
   - Identify proper fix
   - Create fix timeline
   - Plan next deployment

4. **Stakeholder Briefing** (24 hours)
   - Executive summary
   - Customer impact
   - Prevention plan

### Long-Term Actions (1-30 days)

1. **Process Improvement** (1 week)
   - Update deployment checklist
   - Enhance testing coverage
   - Improve monitoring

2. **Training** (2 weeks)
   - Share lessons learned
   - Update runbooks
   - Drill practice

3. **Prevention Measures** (1 month)
   - Implement safeguards
   - Enhance automation
   - Update policies

---

## Troubleshooting

### Common Issues

#### Issue: Rollback Script Fails

**Symptoms:**
- Script exits with error code
- Partial rollback completed

**Diagnosis:**
```bash
# Check script logs
cat logs/rollback/rollback_*.log

# Verify permissions
ls -la scripts/rollback/emergency-rollback.sh
```

**Resolution:**
```bash
# Manual rollback via Fly.io
fly releases --app prismatic
fly releases rollback <VERSION> --app prismatic

# Verify deployment
fly status --app prismatic
```

#### Issue: Health Checks Failing After Rollback

**Symptoms:**
- /health endpoint returns 500
- Services not connecting

**Diagnosis:**
```bash
# Check application logs
fly logs --app prismatic

# Test database connection
psql $DATABASE_URL -c "SELECT 1;"

# Check process status
fly ssh console --app prismatic -C "ps aux | grep beam"
```

**Resolution:**
```bash
# Restart application
fly apps restart prismatic

# Verify health after restart
curl https://prismatic-prod.fly.dev/health

# If still failing, escalate to L2
```

#### Issue: Data Integrity Problems

**Symptoms:**
- State verification failures
- Missing data
- Foreign key violations

**Diagnosis:**
```bash
# Run integrity checks
mix run -e "Prismatic.Rollback.StateSnapshot.verify_integrity()"

# Check database constraints
psql $DATABASE_URL -c "
  SELECT conname, conrelid::regclass
  FROM pg_constraint
  WHERE contype = 'f' AND convalidated = false;
"
```

**Resolution:**
```bash
# Restore from backup (if available)
pg_restore -d $DATABASE_URL backup_latest.dump

# Or restore from snapshot
fly volumes snapshots restore <SNAPSHOT_ID> <VOLUME_ID>

# ESCALATE TO DBA if data loss detected
```

#### Issue: Performance Degradation After Rollback

**Symptoms:**
- Slow response times
- High CPU/memory usage

**Diagnosis:**
```bash
# Check resource usage
fly status --app prismatic

# Review performance metrics
mix run -e "PrismaticWeb.Metrics.current_metrics()"
```

**Resolution:**
```bash
# Scale resources temporarily
fly scale vm performance-2x --app prismatic

# Increase replicas
fly scale count 3 --app prismatic

# Monitor for improvement
```

---

## Appendix

### Rollback Drill Schedule

- **Weekly:** Automated drill (off-hours)
- **Monthly:** Full team drill exercise
- **Quarterly:** Cross-functional disaster recovery drill

### Rollback Metrics

Track these metrics for each rollback:

- **RTO:** Time from decision to recovery
- **RPO:** Data loss (should be zero)
- **Impact:** Users affected
- **Root Cause:** Category of issue
- **Prevention:** Actions taken

### Version History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2025-11-08 | DevOps Team | Initial runbook creation |

### Related Documentation

- [Deployment Playbook](./DEPLOYMENT_PLAYBOOK.md)
- [Incident Response Plan](./INCIDENT_RESPONSE.md)
- [Disaster Recovery Plan](./DISASTER_RECOVERY.md)
- [Monitoring Guide](./MONITORING_GUIDE.md)

---

**Document Classification:** Internal Use Only
**Review Status:** Approved
**Next Review Date:** 2025-12-08

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
