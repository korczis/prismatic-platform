# Rollback and Recovery Procedures - Prismatic IR/PVM

## Overview

This document provides comprehensive rollback and recovery procedures for the Prismatic IR/PVM service in production environments. Use this guide when deployments fail, bugs are discovered, or system integrity is compromised.

## Table of Contents

- [Quick Reference](#quick-reference)
- [Rollback Scenarios](#rollback-scenarios)
- [Application Rollback](#application-rollback)
- [Database Rollback](#database-rollback)
- [Data Recovery](#data-recovery)
- [Emergency Procedures](#emergency-procedures)
- [Post-Incident](#post-incident)

---

## Quick Reference

### Emergency Contacts

**Priority Order**:
1. **On-Call Engineer**: [Contact info]
2. **DevOps Lead**: [Contact info]
3. **Engineering Manager**: [Contact info]
4. **CTO**: [Contact info]

### Critical Commands

```bash
# IMMEDIATE ROLLBACK (Application)
flyctl releases rollback --app prismatic-ir-pvm-production

# EMERGENCY SHUTDOWN
flyctl apps stop --app prismatic-ir-pvm-production

# DATABASE SNAPSHOT RESTORE
flyctl postgres backup restore <snapshot-id> \
  --app prismatic-ir-pvm-production-db

# HEALTH CHECK
curl -I https://prismatic-ir-pvm-production.fly.dev/api/ir-pvm/health
```

### Decision Tree

```
Deployment Issue Detected
        |
        v
Is app responding? --NO--> [Emergency Shutdown] --> [Rollback]
        |
       YES
        |
        v
Is data corrupted? --YES--> [Stop Writes] --> [Database Restore]
        |
       NO
        |
        v
Performance degraded? --YES--> [Rolling Rollback] --> [Monitor]
        |
       NO
        |
        v
Minor bugs? --YES--> [Hotfix] or [Schedule Rollback]
```

---

## Rollback Scenarios

### Scenario 1: Deployment Fails to Start

**Symptoms**:
- Health checks failing
- Application crashes on startup
- Timeout errors

**Action**: Immediate rollback

```bash
# Step 1: Check current release
flyctl releases list --app prismatic-ir-pvm-production

# Step 2: Identify last working release
# Look for "complete" status with recent timestamp

# Step 3: Rollback
flyctl releases rollback v42 --app prismatic-ir-pvm-production

# Step 4: Verify
flyctl status --app prismatic-ir-pvm-production
curl -I https://prismatic-ir-pvm-production.fly.dev/api/ir-pvm/health
```

**Timeline**: <5 minutes

### Scenario 2: Critical Bug in Production

**Symptoms**:
- Data corruption
- Security vulnerability
- Complete feature failure

**Action**: Immediate rollback + data verification

```bash
# Step 1: Stop new traffic (optional)
flyctl secrets set MAINTENANCE_MODE=true \
  --app prismatic-ir-pvm-production

# Step 2: Rollback application
flyctl releases rollback v41 --app prismatic-ir-pvm-production

# Step 3: Verify data integrity
flyctl ssh console --app prismatic-ir-pvm-production \
  -C "/app/bin/prismatic_ir_pvm eval 'PrismaticIrPvm.DataIntegrity.verify_all()'"

# Step 4: Resume traffic if safe
flyctl secrets unset MAINTENANCE_MODE \
  --app prismatic-ir-pvm-production
```

**Timeline**: <15 minutes

### Scenario 3: Database Migration Failure

**Symptoms**:
- Migration errors in logs
- Schema inconsistencies
- Foreign key violations

**Action**: Rollback migration + restore if needed

```bash
# Step 1: Stop application
flyctl apps stop --app prismatic-ir-pvm-production

# Step 2: Rollback migration
flyctl ssh console --app prismatic-ir-pvm-production-db

# In database console:
psql> BEGIN;
psql> DELETE FROM schema_migrations WHERE version = '20251114120000';
psql> -- Manually drop created tables/columns
psql> DROP INDEX IF EXISTS ir_cases_tenant_id_updated_at_index;
psql> COMMIT;

# Step 3: Restart application
flyctl apps start --app prismatic-ir-pvm-production

# Step 4: Verify
flyctl logs --app prismatic-ir-pvm-production
```

**Timeline**: <30 minutes

### Scenario 4: Performance Degradation

**Symptoms**:
- Response times >1s
- CPU/memory spike
- Database connection exhaustion

**Action**: Rolling rollback with monitoring

```bash
# Step 1: Identify if deployment-related
flyctl dashboard metrics --app prismatic-ir-pvm-production

# Step 2: Check recent changes
flyctl releases list --app prismatic-ir-pvm-production

# Step 3: Rolling rollback (gradual)
# First, reduce instance count to minimize impact
flyctl scale count 2 --app prismatic-ir-pvm-production

# Then rollback
flyctl releases rollback v40 --app prismatic-ir-pvm-production

# Step 4: Monitor and scale back up
flyctl scale count 3 --app prismatic-ir-pvm-production
```

**Timeline**: <20 minutes

### Scenario 5: Data Loss/Corruption

**Symptoms**:
- Missing records
- Corrupted JSONB data
- Foreign key inconsistencies

**Action**: Database restore from backup

```bash
# Step 1: IMMEDIATE - Stop all writes
flyctl apps stop --app prismatic-ir-pvm-production

# Step 2: Assess damage
flyctl ssh console --app prismatic-ir-pvm-production-db
psql> SELECT COUNT(*) FROM ir_cases;
psql> SELECT COUNT(*) FROM executions WHERE result->>'corrupted' IS NOT NULL;

# Step 3: Identify last good backup
flyctl postgres backup list --app prismatic-ir-pvm-production-db

# Step 4: Restore from snapshot
flyctl postgres backup restore <snapshot-id> \
  --app prismatic-ir-pvm-production-db

# Step 5: Verify data integrity
psql> SELECT COUNT(*) FROM ir_cases;
psql> -- Run integrity checks

# Step 6: Restart application
flyctl apps start --app prismatic-ir-pvm-production
```

**Timeline**: <60 minutes

---

## Application Rollback

### Automatic Rollback (Fly.io)

**Configure Health Checks**:

```toml
# fly.production.toml
[[http_service.checks]]
  interval = "10s"
  timeout = "2s"
  grace_period = "30s"
  method = "GET"
  path = "/api/ir-pvm/health"

  # Automatic rollback on health check failure
  [http_service.checks.headers]
    X-Health-Check = "production"
```

**Fly.io will automatically**:
- Detect failed health checks
- Stop routing traffic to unhealthy instances
- Keep previous version running if deployment fails

### Manual Rollback

**Step-by-Step**:

```bash
# 1. List releases
flyctl releases list --app prismatic-ir-pvm-production

# Output:
# VERSION  STABLE  TYPE    STATUS      DESCRIPTION
# v44      false   release failed      Migration error
# v43      true    release complete    Feature: New workflow UI
# v42      true    release complete    Fix: Cache invalidation

# 2. Rollback to specific version
flyctl releases rollback v43 --app prismatic-ir-pvm-production

# 3. Monitor rollback
flyctl logs --app prismatic-ir-pvm-production | grep -E "Rollback|Health|Error"

# 4. Verify health
for i in {1..10}; do
  curl -s https://prismatic-ir-pvm-production.fly.dev/api/ir-pvm/health | jq .status
  sleep 2
done

# Expected: All "healthy"
```

### Rollback Verification Checklist

After rollback, verify:

- [ ] **Health checks passing**
  ```bash
  curl -s https://prismatic-ir-pvm-production.fly.dev/api/ir-pvm/health | jq .
  ```

- [ ] **All instances running**
  ```bash
  flyctl status --app prismatic-ir-pvm-production
  # Should show all instances: running
  ```

- [ ] **Database connectivity**
  ```bash
  flyctl ssh console --app prismatic-ir-pvm-production \
    -C "/app/bin/prismatic_ir_pvm eval 'PrismaticIrPvm.Repo.query!(\"SELECT 1\")'"
  ```

- [ ] **No error spikes in logs**
  ```bash
  flyctl logs --app prismatic-ir-pvm-production | grep -c ERROR
  # Should be minimal
  ```

- [ ] **API endpoints responding**
  ```bash
  # Test critical endpoints (via platform integration)
  # Verify workflow creation, execution, retrieval
  ```

---

## Database Rollback

### Migration Rollback

**Safe Migration Rollback** (within same version):

```bash
# 1. Connect to production database
flyctl ssh console --app prismatic-ir-pvm-production

# 2. Run rollback via Ecto
/app/bin/prismatic_ir_pvm eval "
  Ecto.Migrator.run(
    PrismaticIrPvm.Repo,
    :down,
    to: 20251114000005,  # Rollback to this version
    all: false
  )
"

# 3. Verify schema
/app/bin/prismatic_ir_pvm eval "
  Ecto.Migrator.migrations(PrismaticIrPvm.Repo)
  |> Enum.each(&IO.inspect/1)
"
```

**Dangerous Migration Rollback** (with data loss):

```bash
# WARNING: This can cause data loss
# Only use if:
# 1. Data is backed up
# 2. Approved by senior engineer
# 3. Non-production environment tested

# Example: Rollback column addition
flyctl ssh console --app prismatic-ir-pvm-production-db

psql> BEGIN;

-- Check column exists
psql> \d ir_cases;

-- Remove column (DESTRUCTIVE)
psql> ALTER TABLE ir_cases DROP COLUMN new_column;

-- Update schema_migrations
psql> DELETE FROM schema_migrations WHERE version = '20251114120000';

-- Verify
psql> \d ir_cases;

-- Commit only if verified
psql> COMMIT;
-- or ROLLBACK if issues
```

### Schema Verification After Rollback

```sql
-- Verify table structure
SELECT
  table_name,
  column_name,
  data_type,
  is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN ('tenants', 'users', 'ir_cases', 'pvm_programs', 'executions', 'workflow_versions')
ORDER BY table_name, ordinal_position;

-- Verify indexes
SELECT
  schemaname,
  tablename,
  indexname,
  indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;

-- Verify foreign keys
SELECT
  conname AS constraint_name,
  conrelid::regclass AS table_name,
  confrelid::regclass AS referenced_table
FROM pg_constraint
WHERE contype = 'f'
  AND connamespace = 'public'::regnamespace;
```

---

## Data Recovery

### Point-in-Time Recovery (PITR)

**Restore to specific timestamp**:

```bash
# 1. Stop application
flyctl apps stop --app prismatic-ir-pvm-production

# 2. Identify snapshot closest to desired time
flyctl postgres backup list --app prismatic-ir-pvm-production-db

# 3. Create test database from snapshot
flyctl postgres create \
  --name prismatic-ir-pvm-recovery \
  --from-snapshot <snapshot-id>

# 4. Verify data in recovery database
flyctl ssh console --app prismatic-ir-pvm-recovery

# 5. If verified, promote recovery database
# (Manual process: export data, import to production)

# 6. Restart application
flyctl apps start --app prismatic-ir-pvm-production
```

### Selective Data Recovery

**Recover specific records**:

```sql
-- 1. Export specific data from backup
-- Connect to snapshot database
flyctl postgres create --from-snapshot <snapshot-id>

-- 2. Extract affected records
COPY (
  SELECT *
  FROM ir_cases
  WHERE tenant_id = '<affected-tenant>'
    AND updated_at BETWEEN '2025-11-14 10:00:00' AND '2025-11-14 12:00:00'
) TO STDOUT WITH CSV HEADER;

-- 3. Import to production (after verification)
-- Connect to production database
COPY ir_cases FROM STDIN WITH CSV HEADER;
-- Paste exported data

-- 4. Verify integrity
SELECT COUNT(*) FROM ir_cases WHERE tenant_id = '<affected-tenant>';
```

### Data Corruption Recovery

**Fix corrupted JSONB data**:

```sql
-- 1. Identify corrupted records
SELECT
  id,
  case_id,
  nodes::text,
  edges::text
FROM ir_cases
WHERE nodes IS NULL
   OR edges IS NULL
   OR NOT (nodes ? 'id')  -- Missing required fields
   OR jsonb_typeof(nodes) != 'array';

-- 2. Backup corrupted records
CREATE TABLE ir_cases_corrupted_backup AS
SELECT * FROM ir_cases WHERE id IN (<corrupted-ids>);

-- 3. Restore from backup or reconstruct
UPDATE ir_cases
SET
  nodes = (SELECT nodes FROM ir_cases_backup WHERE id = ir_cases.id),
  edges = (SELECT edges FROM ir_cases_backup WHERE id = ir_cases.id)
WHERE id IN (<corrupted-ids>);

-- 4. Verify fix
SELECT * FROM ir_cases WHERE id IN (<corrupted-ids>);

-- 5. Drop backup table when verified
DROP TABLE ir_cases_corrupted_backup;
```

---

## Emergency Procedures

### Complete System Failure

**Total outage scenario**:

```bash
# STEP 1: STOP THE BLEEDING
flyctl apps stop --app prismatic-ir-pvm-production

# STEP 2: ASSESS DAMAGE
# Check application logs
flyctl logs --app prismatic-ir-pvm-production | tail -500 > incident_logs.txt

# Check database status
flyctl postgres db list --app prismatic-ir-pvm-production-db

# Check metrics
flyctl dashboard metrics --app prismatic-ir-pvm-production

# STEP 3: TRIAGE
# Determine root cause:
# - Application bug? --> Rollback application
# - Database corruption? --> Restore database
# - Infrastructure failure? --> Contact Fly.io support
# - DDoS/attack? --> Contact security team

# STEP 4: EXECUTE RECOVERY
# Based on triage, execute appropriate recovery procedure

# STEP 5: VERIFY AND RESTART
# Run full verification checklist before restarting
./scripts/production_verification.sh

# STEP 6: GRADUAL RESTART
# Start with 1 instance
flyctl scale count 1 --app prismatic-ir-pvm-production
flyctl apps start --app prismatic-ir-pvm-production

# Monitor for 10 minutes
flyctl logs --app prismatic-ir-pvm-production | grep -E "ERROR|WARN"

# If stable, scale up
flyctl scale count 2 --app prismatic-ir-pvm-production
# Wait 10 minutes, monitor
flyctl scale count 3 --app prismatic-ir-pvm-production
```

### Region Failure

**Multi-region failover**:

```bash
# 1. Verify primary region down
flyctl status --app prismatic-ir-pvm-production

# 2. Force traffic to secondary region
flyctl regions set sjc --app prismatic-ir-pvm-production
# (Removes 'iad' temporarily)

# 3. Scale up secondary region
flyctl scale count 3 --region sjc --app prismatic-ir-pvm-production

# 4. Monitor secondary region
flyctl logs --region sjc --app prismatic-ir-pvm-production

# 5. When primary recovers, rebalance
flyctl regions set iad sjc --app prismatic-ir-pvm-production
flyctl scale count 2 --region iad --app prismatic-ir-pvm-production
flyctl scale count 1 --region sjc --app prismatic-ir-pvm-production
```

### Database Cluster Failure

**PostgreSQL HA failover**:

```bash
# Fly.io handles automatic failover for HA clusters
# Manual intervention only if automatic failover fails

# 1. Check cluster status
flyctl postgres db list --app prismatic-ir-pvm-production-db

# 2. Check replication status
flyctl ssh console --app prismatic-ir-pvm-production-db
psql> SELECT * FROM pg_stat_replication;

# 3. If primary down, manually promote replica
flyctl postgres failover --app prismatic-ir-pvm-production-db

# 4. Verify new primary
flyctl postgres db list --app prismatic-ir-pvm-production-db
```

---

## Post-Incident

### Incident Report Template

```markdown
# Incident Report: [Brief Description]

**Date**: 2025-11-14
**Duration**: [Start time] - [End time] ([Total duration])
**Severity**: [Critical/High/Medium/Low]
**Impact**: [Number of affected users/tenants]

## Summary
[2-3 sentence summary of what happened]

## Timeline
- **HH:MM** - Issue detected
- **HH:MM** - Investigation started
- **HH:MM** - Root cause identified
- **HH:MM** - Rollback initiated
- **HH:MM** - Service restored
- **HH:MM** - Incident resolved

## Root Cause
[Detailed analysis of what caused the issue]

## Impact
- **Users affected**: [number]
- **Tenants affected**: [number]
- **Data loss**: [Yes/No, details]
- **Downtime**: [total minutes]

## Resolution
[What actions were taken to resolve the issue]

## Rollback Details
- **Application version**: Rolled back from v44 to v43
- **Database changes**: [None/Rolled back migration XYZ]
- **Data restored**: [Yes/No, from which backup]

## Preventive Measures
1. [Action item 1]
2. [Action item 2]
3. [Action item 3]

## Lessons Learned
- [Lesson 1]
- [Lesson 2]

## Action Items
- [ ] [Owner] - [Action] - [Due date]
- [ ] [Owner] - [Action] - [Due date]
```

### Post-Rollback Verification

**Complete Verification Checklist**:

```bash
#!/bin/bash
# scripts/post_rollback_verification.sh

echo "=== Post-Rollback Verification ==="
echo

# 1. Application Health
echo "1. Checking application health..."
curl -s https://prismatic-ir-pvm-production.fly.dev/api/ir-pvm/health | jq .
echo

# 2. Instance Status
echo "2. Checking instance status..."
flyctl status --app prismatic-ir-pvm-production
echo

# 3. Database Connection
echo "3. Checking database connection..."
flyctl ssh console --app prismatic-ir-pvm-production \
  -C "/app/bin/prismatic_ir_pvm eval 'PrismaticIrPvm.Repo.query!(\"SELECT 1\") |> IO.inspect()'"
echo

# 4. Error Rate
echo "4. Checking error rate (last 10 minutes)..."
flyctl logs --app prismatic-ir-pvm-production | grep -c "ERROR"
echo

# 5. Cache Status
echo "5. Checking cache status..."
flyctl ssh console --app prismatic-ir-pvm-production \
  -C "/app/bin/prismatic_ir_pvm eval 'PrismaticIrPvm.Cache.stats() |> IO.inspect()'"
echo

# 6. Sample Operations
echo "6. Testing sample operations..."
# (Implement API tests via platform integration)
echo

echo "=== Verification Complete ==="
```

### Continuous Improvement

**Rollback Metrics to Track**:

1. **Rollback Frequency**: How often are rollbacks needed?
2. **Time to Detect**: How long until issues are detected?
3. **Time to Rollback**: How long does rollback take?
4. **Data Loss**: Was any data lost?
5. **Root Causes**: What are common failure patterns?

**Quarterly Rollback Drills**:

```bash
# Practice rollback procedures in staging
# Schedule: First Friday of each quarter

# 1. Deploy intentionally broken version to staging
# 2. Detect issue (automated monitoring)
# 3. Execute rollback procedure
# 4. Verify recovery
# 5. Document time taken and lessons learned
```

---

## Rollback Prevention

### Pre-Deployment Checks

**Automated Gate Checklist**:

```bash
# .github/workflows/deploy-production.yml

- name: Pre-deployment Checks
  run: |
    # 1. All tests pass
    mix test --cover --min-coverage 90

    # 2. No compilation warnings
    mix compile --warnings-as-errors

    # 3. Database migrations tested in staging
    ./scripts/verify_migrations_staging.sh

    # 4. Performance benchmarks within limits
    ./scripts/performance_benchmark.sh

    # 5. Security scan clean
    mix deps.audit

    # 6. Database backup exists
    flyctl postgres backup list --app prismatic-ir-pvm-production-db | grep "$(date +%Y-%m-%d)"
```

### Deployment Safety

**Blue-Green Deployment** (future enhancement):

```bash
# Deploy to "green" environment
flyctl deploy --app prismatic-ir-pvm-production-green

# Test green environment
./scripts/smoke_test.sh https://prismatic-ir-pvm-production-green.fly.dev

# If successful, switch traffic
flyctl proxy 80:443 prismatic-ir-pvm-production-green

# If issues, instant rollback
flyctl proxy 80:443 prismatic-ir-pvm-production-blue
```

**Canary Deployment** (gradual rollout):

```bash
# Deploy to 10% of instances first
flyctl deploy --strategy canary --app prismatic-ir-pvm-production

# Monitor for 30 minutes
# If metrics good, deploy to 50%
# If metrics good, deploy to 100%
# If any issues, automatic rollback
```

---

## Appendix: Rollback Scripts

### Automated Rollback Script

```bash
#!/bin/bash
# scripts/emergency_rollback.sh

set -e

APP="prismatic-ir-pvm-production"

echo "=== EMERGENCY ROLLBACK INITIATED ==="
echo "App: $APP"
echo "Time: $(date)"
echo

# 1. Get current version
CURRENT=$(flyctl releases list --app $APP --json | jq -r '.[0].version')
echo "Current version: $CURRENT"

# 2. Get previous stable version
PREVIOUS=$(flyctl releases list --app $APP --json | \
  jq -r '.[] | select(.stable == true) | .version' | head -2 | tail -1)
echo "Rolling back to: $PREVIOUS"

# 3. Confirm (if not in emergency mode)
if [ "$1" != "--emergency" ]; then
  read -p "Proceed with rollback? (yes/no): " CONFIRM
  if [ "$CONFIRM" != "yes" ]; then
    echo "Rollback cancelled"
    exit 1
  fi
fi

# 4. Execute rollback
echo "Executing rollback..."
flyctl releases rollback $PREVIOUS --app $APP

# 5. Wait for deployment
echo "Waiting for rollback to complete..."
sleep 30

# 6. Verify health
echo "Verifying health..."
for i in {1..10}; do
  STATUS=$(curl -s https://$APP.fly.dev/api/ir-pvm/health | jq -r '.status')
  echo "Health check $i/10: $STATUS"

  if [ "$STATUS" == "healthy" ]; then
    echo "✓ Rollback successful"
    exit 0
  fi

  sleep 5
done

echo "✗ Rollback completed but health checks failing"
echo "Manual intervention required"
exit 1
```

### Database Snapshot Automation

```bash
#!/bin/bash
# scripts/create_pre_deployment_snapshot.sh

DB_APP="prismatic-ir-pvm-production-db"

echo "Creating pre-deployment snapshot..."
SNAPSHOT_ID=$(flyctl postgres backup create --app $DB_APP | \
  grep "Snapshot created" | awk '{print $NF}')

echo "Snapshot ID: $SNAPSHOT_ID"
echo "Saving to deployment metadata..."

echo "{
  \"snapshot_id\": \"$SNAPSHOT_ID\",
  \"created_at\": \"$(date -Iseconds)\",
  \"app\": \"$DB_APP\"
}" > .deployment_snapshot.json

echo "Snapshot created successfully"
```

---

## Emergency Contact Card

**Print and keep accessible**:

```
┌────────────────────────────────────────────┐
│  PRISMATIC IR/PVM EMERGENCY ROLLBACK       │
├────────────────────────────────────────────┤
│                                            │
│  IMMEDIATE ROLLBACK:                       │
│  $ flyctl releases rollback \              │
│      --app prismatic-ir-pvm-production     │
│                                            │
│  EMERGENCY SHUTDOWN:                       │
│  $ flyctl apps stop \                      │
│      --app prismatic-ir-pvm-production     │
│                                            │
│  DATABASE RESTORE:                         │
│  $ flyctl postgres backup restore \        │
│      <snapshot-id> \                       │
│      --app prismatic-ir-pvm-production-db  │
│                                            │
│  HEALTH CHECK:                             │
│  $ curl https://prismatic-ir-pvm-\         │
│      production.fly.dev/api/ir-pvm/health  │
│                                            │
│  ON-CALL: [Phone Number]                   │
│  DEVOPS LEAD: [Phone Number]               │
│  ESCALATION: [Phone Number]                │
│                                            │
└────────────────────────────────────────────┘
```

---

**Last Updated**: 2025-11-14
**Maintainer**: DELTA Squad - Production Deployment Team
**Version**: 1.0.0
**Emergency Hotline**: [To be configured]

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
