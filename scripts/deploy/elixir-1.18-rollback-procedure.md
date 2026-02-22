# Elixir 1.18 Rollback Procedure

**Version**: 1.0
**Date**: 2025-11-02
**Platform**: Prismatic Platform
**Rollback Window**: 48 hours from deployment

---

## Executive Summary

This document provides step-by-step instructions for rolling back the Elixir 1.18 + OTP 28 deployment to the previous stable version (Elixir 1.17.3 + OTP 26.2) in case critical issues are detected.

**Rollback Time**: ~5-10 minutes (depending on deployment method)
**Downtime**: < 2 minutes (with blue-green deployment)
**Risk Level**: LOW (well-tested procedure)

---

## Rollback Triggers

**CRITICAL - Immediate Rollback Required**:
- ❌ Error rate > 1% increase from baseline
- ❌ Response time > 50% degradation
- ❌ Memory leak detected (continuous growth pattern)
- ❌ Critical feature complete failure
- ❌ LiveView WebSocket mass disconnections
- ❌ Database connection pool exhaustion
- ❌ OTP application crash loops

**WARNING - Consider Rollback**:
- ⚠️ Error rate > 0.5% increase sustained for 30 minutes
- ⚠️ Response time > 25% degradation sustained for 1 hour
- ⚠️ CPU usage > 80% sustained for 30 minutes
- ⚠️ Memory usage increase > 30% from baseline
- ⚠️ Test suite failures on production deployment
- ⚠️ Performance regression > 20% on key metrics

**MONITOR - No Immediate Action**:
- ℹ️ Transient errors < 0.1%
- ℹ️ Response time variations < 10%
- ℹ️ Temporary CPU/memory spikes during warmup
- ℹ️ Non-critical warnings in logs

---

## Pre-Rollback Checklist

**BEFORE initiating rollback, complete these steps**:

- [ ] **Verify Issue Severity**: Confirm the issue meets rollback criteria
- [ ] **Capture Evidence**: Take screenshots, save logs, export metrics
- [ ] **Notify Stakeholders**: Alert team via Slack/email/PagerDuty
- [ ] **Document Root Cause**: Record what triggered the rollback decision
- [ ] **Backup Current State**: Export current database, logs, and configs
- [ ] **Verify Rollback Target**: Confirm previous version is available and healthy
- [ ] **Alert Monitoring**: Disable alerting temporarily to avoid noise
- [ ] **Communication**: Post status update on status page

---

## Rollback Methods

### Method 1: Docker/Container Rollback (Fastest - 2 minutes)

**Use Case**: Containerized deployments (Docker, Kubernetes, Fly.io)

**Prerequisites**:
- Previous container image available
- Blue-green deployment setup
- Load balancer configured

**Steps**:

```bash
# 1. Verify previous image exists
docker images | grep prismatic | grep elixir-1.17

# Expected output:
# prismatic/platform  elixir-1.17  abc123def456  2 days ago  500MB

# 2. Stop current container (Elixir 1.18)
docker stop prismatic-web-1.18

# 3. Start previous container (Elixir 1.17)
docker start prismatic-web-1.17

# OR if using docker-compose:
docker-compose -f docker-compose.elixir-1.17.yml up -d

# 4. Verify health
curl http://localhost:4000/api/health
# Should return: HTTP 200 OK

# 5. Switch load balancer traffic
# (depends on your load balancer - example for nginx)
sudo systemctl reload nginx

# 6. Monitor for 5 minutes
watch -n 5 'curl -s http://localhost:4000/api/health | jq'

# 7. Remove failed container once stable
docker rm prismatic-web-1.18
```

**Expected Time**: 2-5 minutes
**Downtime**: < 30 seconds (during container switch)

---

### Method 2: Kubernetes Rollback (Production - 3 minutes)

**Use Case**: Kubernetes deployments

**Prerequisites**:
- Previous deployment available in rollout history
- kubectl configured
- Access to cluster

**Steps**:

```bash
# 1. Check deployment history
kubectl rollout history deployment/prismatic-web -n production

# Expected output:
# REVISION  CHANGE-CAUSE
# 1         Elixir 1.17.3 + OTP 26.2
# 2         Elixir 1.18.1 + OTP 28.0 (current)

# 2. Rollback to previous revision
kubectl rollout undo deployment/prismatic-web -n production

# Alternative: Rollback to specific revision
kubectl rollout undo deployment/prismatic-web --to-revision=1 -n production

# 3. Watch rollback progress
kubectl rollout status deployment/prismatic-web -n production

# Expected output:
# Waiting for deployment "prismatic-web" rollout to finish: 1 old replicas are pending termination...
# deployment "prismatic-web" successfully rolled out

# 4. Verify pods are running
kubectl get pods -n production | grep prismatic-web

# Expected output:
# prismatic-web-abc123-xyz  1/1  Running  0  1m

# 5. Check logs for startup
kubectl logs -f deployment/prismatic-web -n production --tail=50

# 6. Verify health endpoint
kubectl port-forward deployment/prismatic-web 4000:4000 -n production &
curl http://localhost:4000/api/health

# 7. Monitor metrics
kubectl top pods -n production | grep prismatic-web
```

**Expected Time**: 3-5 minutes
**Downtime**: 0 seconds (rolling update)

---

### Method 3: Fly.io Rollback (Cloud - 5 minutes)

**Use Case**: Fly.io deployments

**Prerequisites**:
- Fly CLI installed and authenticated
- Access to Prismatic Fly.io organization

**Steps**:

```bash
# 1. List deployment history
fly releases -a prismatic-production

# Expected output:
# VERSION  STATUS   DESCRIPTION                          DEPLOYED
# v12      success  Deploy image (Elixir 1.18)           2h ago
# v11      success  Deploy image (Elixir 1.17)           2 days ago

# 2. Rollback to previous version
fly releases rollback v11 -a prismatic-production

# Alternative: Quick rollback to last stable
fly releases rollback -a prismatic-production

# 3. Monitor rollback progress
fly status -a prismatic-production

# Expected output:
# Machines
# PROCESS  ID       VERSION  REGION  STATE   HEALTH  CHECKS  LAST UPDATED
# app      abc123   v11      iad     started healthy 1/1     2m ago

# 4. Check application logs
fly logs -a prismatic-production

# 5. Verify health endpoint
fly ssh console -a prismatic-production -C "curl http://localhost:4000/api/health"

# 6. Scale if needed
fly scale count 3 -a prismatic-production

# 7. Monitor metrics
fly status --all -a prismatic-production
```

**Expected Time**: 5-7 minutes
**Downtime**: < 1 minute (during machine replacement)

---

### Method 4: Systemd Service Rollback (Bare Metal - 10 minutes)

**Use Case**: Bare metal or VM deployments using systemd

**Prerequisites**:
- Previous release build available
- systemd service configured
- SSH access to server

**Steps**:

```bash
# 1. SSH to production server
ssh production-server

# 2. Stop current service
sudo systemctl stop prismatic

# 3. Verify service stopped
sudo systemctl status prismatic
# Expected: "inactive (dead)"

# 4. Switch to previous release directory
cd /opt/prismatic/releases
ls -la

# Expected output:
# elixir-1.17.3-20251030/  (previous)
# elixir-1.18.1-20251102/  (current)

# 5. Update symlink to previous version
sudo rm /opt/prismatic/current
sudo ln -s /opt/prismatic/releases/elixir-1.17.3-20251030 /opt/prismatic/current

# 6. Verify symlink
ls -la /opt/prismatic/current
# Expected: current -> releases/elixir-1.17.3-20251030

# 7. Start service with previous version
sudo systemctl start prismatic

# 8. Verify service started
sudo systemctl status prismatic
# Expected: "active (running)"

# 9. Check application logs
sudo journalctl -u prismatic -f --since "1 minute ago"

# 10. Verify health endpoint
curl http://localhost:4000/api/health
# Expected: HTTP 200 OK

# 11. Monitor for 5 minutes
watch -n 10 'curl -s http://localhost:4000/api/health | jq'

# 12. Enable service on boot (if disabled)
sudo systemctl enable prismatic
```

**Expected Time**: 8-10 minutes
**Downtime**: 2-3 minutes (service restart)

---

### Method 5: Mix Release Rollback (Development/Staging - 15 minutes)

**Use Case**: Local development, staging environments, manual deployments

**Prerequisites**:
- Previous Elixir version installed (via ASDF)
- Git repository access
- Mix environment configured

**Steps**:

```bash
# 1. Stop Phoenix server
# If running in foreground: Ctrl+C
# If running as daemon:
pkill -f "beam.*phx.server"

# 2. Verify processes stopped
ps aux | grep beam
# Should show no prismatic-related processes

# 3. Switch git branch/tag to previous version
git fetch --all
git log --oneline | head -20

# Find the commit BEFORE Elixir 1.18 upgrade
# Example: git checkout abc123def  (commit hash before upgrade)
git checkout <commit-hash-before-1.18-upgrade>

# Alternative: Use git tag
git checkout elixir-1.17.3-stable

# 4. Switch ASDF to Elixir 1.17
asdf install erlang 26.2.5
asdf install elixir 1.17.3-otp-26

asdf local erlang 26.2.5
asdf local elixir 1.17.3-otp-26

# 5. Verify correct versions
elixir --version
# Expected: Elixir 1.17.3 (compiled with Erlang/OTP 26)

erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().' -noshell
# Expected: "26"

# 6. Clean build artifacts
mix clean
rm -rf _build/
rm -rf deps/

# 7. Get dependencies
mix deps.get
mix deps.compile

# 8. Compile application
MIX_ENV=prod mix compile

# 9. Run database migrations (if needed - rollback any new migrations)
# WARNING: Only if database schema changed
# mix ecto.rollback --step=1  # Rollback last migration
# Repeat for each migration added after 1.17

# 10. Build release (if using releases)
MIX_ENV=prod mix release

# 11. Start Phoenix server
MIX_ENV=prod mix phx.server

# Alternative: Start as daemon
MIX_ENV=prod elixir --detached -S mix phx.server

# 12. Verify health endpoint
sleep 10  # Wait for startup
curl http://localhost:4000/api/health
# Expected: HTTP 200 OK

# 13. Check logs
tail -f /var/log/prismatic/erlang.log

# 14. Run smoke tests
mix test --only smoke
```

**Expected Time**: 12-15 minutes
**Downtime**: 3-5 minutes (during rebuild)

---

## Post-Rollback Verification

**MANDATORY checks after rollback - ALL must pass**:

### 1. Health Endpoint Check
```bash
curl -v http://localhost:4000/api/health

# Expected output:
# HTTP/1.1 200 OK
# {"status":"healthy","version":"1.17.3","timestamp":"2025-11-02T..."}
```

### 2. LiveView Dashboard Check
```bash
# Open browser and verify:
# - http://localhost:4000/dashboard (loads correctly)
# - http://localhost:4000/telemetry-metrics (shows data)
# - http://localhost:4000/llm-comparison (functional)
# - All WebSocket connections stable (check browser console)
```

### 3. Database Connectivity
```bash
# Test database connection
MIX_ENV=prod mix run -e "Prismatic.Repo.query!(\"SELECT 1\")"

# Expected output:
# %Postgrex.Result{...}
```

### 4. Application Logs Review
```bash
# Check for errors in startup logs
tail -n 100 /var/log/prismatic/erlang.log | grep "\[error\]"

# Expected: No critical errors (only expected warnings)
```

### 5. Performance Baseline
```bash
# Run performance test suite
mix test --only performance

# Verify response times back to baseline:
# - p50 latency: < 50ms
# - p95 latency: < 200ms
# - p99 latency: < 500ms
```

### 6. Test Suite Validation
```bash
# Run full test suite
mix test

# Expected:
# - 650+ tests passing
# - Only 3 pre-existing timing failures (if any)
# - Zero new failures
```

### 7. Memory & CPU Monitoring
```bash
# Monitor for 10 minutes
./scripts/deploy/elixir-1.18-post-deploy-monitor.sh 10

# Expected:
# - Memory usage back to baseline (~450-500MB)
# - CPU usage normal (< 30% average)
# - No memory leaks (stable over time)
```

---

## Rollback Decision Tree

```
┌─────────────────────────────┐
│   Issue Detected            │
└─────────────┬───────────────┘
              │
              ▼
    ┌─────────────────────┐
    │ Critical Issue?     │
    │ (See triggers list) │
    └─────┬───────────────┘
          │
    ┌─────┴─────┐
    │           │
   YES         NO
    │           │
    │           ▼
    │     ┌──────────────┐
    │     │ Monitor for  │
    │     │ 30 more mins │
    │     └──────┬───────┘
    │            │
    │       ┌────┴────┐
    │       │         │
    │    WORSE    BETTER
    │       │         │
    ▼       ▼         ▼
┌─────────────┐   ┌──────────┐
│  ROLLBACK   │   │ CONTINUE │
│  NOW        │   │ MONITOR  │
└─────────────┘   └──────────┘
```

---

## Communication Protocol

### During Rollback

**Stakeholder Notifications**:

1. **Immediate Alert** (within 1 minute of rollback decision):
   ```
   Subject: 🚨 PRODUCTION ROLLBACK IN PROGRESS - Elixir 1.18

   Team,

   We are initiating an emergency rollback from Elixir 1.18 to 1.17 due to:
   [CRITICAL ISSUE DESCRIPTION]

   Estimated downtime: < 5 minutes
   ETA for completion: [TIME]
   Status updates: Every 5 minutes

   Lead: [ENGINEER NAME]
   Incident Channel: #incident-[NUMBER]
   ```

2. **Progress Updates** (every 5 minutes):
   ```
   UPDATE: Rollback 50% complete
   - Container switched to 1.17 ✅
   - Health checks passing ✅
   - Monitoring startup...
   ```

3. **Completion Notice**:
   ```
   ✅ ROLLBACK COMPLETE

   Elixir 1.17 is now running in production.
   All health checks passing.
   Monitoring for next 1 hour.

   Post-incident review scheduled for [TIME].
   ```

### Post-Rollback

**Internal Post-Mortem Template**:

```markdown
# Elixir 1.18 Deployment Rollback - Post-Incident Report

**Date**: 2025-11-02
**Duration**: [START] - [END] (Total: X minutes)
**Downtime**: X minutes
**Impact**: [USER IMPACT DESCRIPTION]

## Timeline

- 14:00 - Deployment started (Elixir 1.18)
- 14:15 - Issue first detected: [DESCRIPTION]
- 14:20 - Rollback decision made
- 14:25 - Rollback initiated
- 14:30 - Rollback completed
- 14:35 - Verification successful

## Root Cause

[DETAILED ROOT CAUSE ANALYSIS]

## What Went Wrong

1. [ISSUE 1]
2. [ISSUE 2]

## What Went Right

1. [SUCCESSFUL ASPECT 1]
2. [SUCCESSFUL ASPECT 2]

## Action Items

- [ ] [ACTION 1] - Owner: [NAME] - Due: [DATE]
- [ ] [ACTION 2] - Owner: [NAME] - Due: [DATE]

## Lessons Learned

1. [LESSON 1]
2. [LESSON 2]

## Next Steps for Elixir 1.18 Deployment

1. [FIX REQUIRED]
2. [ADDITIONAL TESTING NEEDED]
3. [RE-DEPLOYMENT PLAN]
```

---

## Prevention Measures

### Pre-Deployment Improvements

After a rollback, implement these before next attempt:

1. **Enhanced Pre-Deployment Testing**:
   ```bash
   # Add to pre-deploy checklist:
   ./scripts/deploy/elixir-1.18-pre-deploy-check.sh
   mix test --include integration --include e2e
   mix test --only performance  # Performance regression tests
   ```

2. **Staging Environment Validation**:
   ```bash
   # Deploy to staging first, monitor for 48 hours
   fly deploy --config fly.staging.toml
   ./scripts/deploy/elixir-1.18-post-deploy-monitor.sh 2880  # 48 hours
   ```

3. **Blue-Green Deployment Setup**:
   - Maintain parallel Elixir 1.17 and 1.18 environments
   - Route 10% traffic to 1.18 initially
   - Gradually increase to 100% over 24 hours
   - Instant rollback = route 100% back to 1.17

4. **Automated Rollback Triggers**:
   ```bash
   # Add to monitoring system:
   if error_rate > 1%; then
     trigger_automatic_rollback
   fi
   ```

---

## Rollback Artifacts

**Files to Preserve After Rollback**:

1. **Deployment Logs**:
   ```bash
   cp /var/log/prismatic/erlang.log \
      /var/log/prismatic/rollback-$(date +%Y%m%d-%H%M%S).log
   ```

2. **Metrics Export**:
   ```bash
   # Export Telemetry metrics from failed deployment
   curl http://localhost:4000/api/telemetry/export \
      > /tmp/elixir-1.18-metrics-$(date +%Y%m%d-%H%M%S).json
   ```

3. **Error Reports**:
   ```bash
   # Collect all errors from monitoring period
   grep "\[error\]" /var/log/prismatic/*.log \
      > /tmp/elixir-1.18-errors-$(date +%Y%m%d-%H%M%S).txt
   ```

4. **Database Snapshot** (if schema changes occurred):
   ```bash
   pg_dump prismatic_production \
      > /backups/pre-rollback-$(date +%Y%m%d-%H%M%S).sql
   ```

---

## FAQ

**Q: How long is the rollback window?**
A: 48 hours from deployment. After 48 hours, previous version artifacts may be cleaned up.

**Q: Will we lose data during rollback?**
A: No. Rollback only affects application code, not database data. Database migrations are handled separately.

**Q: Can we rollback database migrations?**
A: Yes, but carefully. See "Mix Release Rollback" section step 9. Only rollback migrations if schema changes were introduced.

**Q: What if rollback fails?**
A: Escalate to senior engineer. May need to:
  1. Restore from backup
  2. Deploy emergency hotfix
  3. Engage vendor support (Fly.io, AWS, etc.)

**Q: How do we prevent this in the future?**
A: See "Prevention Measures" section. Key: Better staging validation, gradual rollout, automated monitoring.

**Q: Who can initiate a rollback?**
A: DevOps engineers, SREs, or on-call engineer. Notify team lead within 5 minutes.

---

## Contact Information

**Emergency Escalation**:
- On-Call Engineer: [PHONE/PAGER]
- DevOps Lead: [CONTACT]
- CTO: [CONTACT]

**Incident Management**:
- PagerDuty: [LINK]
- Slack Channel: #incidents
- Status Page: https://status.prismatic.io

---

**Document Version**: 1.0
**Last Updated**: 2025-11-02
**Maintained By**: DevOps Team
**Review Frequency**: After each deployment/rollback

---

**End of Rollback Procedure**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
