# Emergency Recovery Procedures
**Version**: 1.0.0  
**Created**: 2026-05-30  
**Authority**: Immediate crisis response protocols  

## 🚨 CRITICAL ALERT TRIGGERS

### Integration Failure Triggers
- **Merge conflicts > 50 files**: Immediate work preservation required
- **Pre-commit hook failures**: ZERO/SEAL/PERF/HYGIENE violations block progress
- **Worktree corruption**: `git status` shows inconsistent state
- **Branch divergence**: >20 commits ahead/behind main

### Deployment Failure Triggers  
- **Fly.io deploy timeout**: >10min without completion
- **Health check failures**: 2+ consecutive smoke test failures
- **Database migration failures**: Schema incompatibility detected
- **Service startup failures**: Critical services down >60s

### Production Issue Triggers
- **Response time degradation**: >250ms page load (PERF pillar violation)
- **Error rate spike**: >5% 5xx responses in 5min window
- **Database connection exhaustion**: Pool utilization >90%
- **Memory/CPU alerts**: >85% sustained usage >5min

---

## 🛡️ RECOVERY PROCEDURES

### 1. Integration Failure Recovery

#### Immediate Actions (< 2 minutes)
```bash
# Preserve work state
git stash push -u -m "EMERGENCY_BACKUP_$(date +%s)"
git tag emergency-backup-$(date +%s) HEAD

# Document failure context
echo "FAILURE: $(git status --porcelain | wc -l) files affected" >> /tmp/emergency-log-$(date +%s).txt
echo "BRANCH: $(git branch --show-current)" >> /tmp/emergency-log-$(date +%s).txt
echo "CONFLICTS: $(git diff --name-only --diff-filter=U | wc -l)" >> /tmp/emergency-log-$(date +%s).txt
```

#### Alternative Integration Paths
```bash
# Option 1: Create rescue branch
git checkout -b emergency-rescue-$(date +%s)
git reset --soft HEAD~1  # Preserve changes, undo commit

# Option 2: Worktree evacuation
just wt-new emergency emergency-$(date +%s)
cp -r .git/worktrees/current/* ../prismatic-worktrees/emergency-*/

# Option 3: Cherry-pick isolation
git log --oneline main..HEAD | tee /tmp/commits-to-preserve.txt
git checkout main
git checkout -b selective-integration-$(date +%s)
# Manual cherry-pick from /tmp/commits-to-preserve.txt
```

### 2. Deployment Failure Recovery

#### Quick Rollback (< 30 seconds)
```bash
# Immediate production rollback
just production-recover
# This executes: flyctl deploy --rollback --app prismatic-prod

# Verify rollback success
just production-status
```

#### Emergency Bypass Procedures
```bash
# ONLY when justified - requires audit trail
export PRISMATIC_EMERGENCY_OVERRIDE=1
export EMERGENCY_JUSTIFICATION="Critical production outage - [issue/incident ID]"

# Emergency deploy with minimal checks
flyctl deploy --app prismatic-prod --strategy=immediate --skip-release-command

# MANDATORY: Immediate audit trail
echo "EMERGENCY BYPASS: $(date)" >> docs/operations/emergency-audit.log
echo "JUSTIFICATION: $EMERGENCY_JUSTIFICATION" >> docs/operations/emergency-audit.log
echo "OPERATOR: $(whoami)" >> docs/operations/emergency-audit.log
```

### 3. Production Issue Recovery

#### Service Health Recovery
```bash
# Restart services without deployment
flyctl restart --app prismatic-prod

# Database connection recovery  
flyctl ssh console --app prismatic-prod -C "kill -USR1 \$(pgrep beam.smp)"

# Clear caches
curl -X POST https://prismatic-prod.fly.dev/api/v1/admin/cache/clear \
     -H "Authorization: Bearer $ADMIN_TOKEN"
```

#### Performance Recovery
```bash
# Enable emergency performance mode
flyctl scale count 3 --app prismatic-prod  # Scale out
flyctl scale vm shared-cpu-2x --app prismatic-prod  # Scale up

# Verify performance restoration
just smoke-test production | grep -E "(ms|PASS|FAIL)"
```

---

## 📊 MONITORING GUARDRAILS

### Pre-Operation Health Check
```bash
#!/bin/bash
# scripts/emergency/pre-operation-health.sh

HEALTH_SCORE=$(mix health.score | grep "Score:" | awk '{print $2}' | cut -d'/' -f1)
ACTIVE_WORKTREES=$(find ../prismatic-worktrees -name ".git" 2>/dev/null | wc -l)
UNSTAGED_COUNT=$(git status --porcelain | wc -l)

echo "PRE-OPERATION HEALTH:"
echo "  Health Score: $HEALTH_SCORE/100"
echo "  Active Worktrees: $ACTIVE_WORKTREES" 
echo "  Unstaged Changes: $UNSTAGED_COUNT"

# Alert thresholds
if (( $(echo "$HEALTH_SCORE < 85" | bc -l) )); then
    echo "⚠️  WARNING: Health score below emergency threshold (85)"
fi

if (( ACTIVE_WORKTREES > 3 )); then
    echo "⚠️  WARNING: High worktree count may indicate integration debt"
fi

if (( UNSTAGED_COUNT > 20 )); then
    echo "⚠️  WARNING: High unstaged change count increases recovery complexity"
fi
```

### Live Production Monitoring
```bash
#!/bin/bash
# scripts/emergency/production-monitor.sh

while true; do
    RESPONSE_TIME=$(curl -w "%{time_total}" -s -o /dev/null https://prismatic-prod.fly.dev)
    HEALTH_STATUS=$(curl -s https://prismatic-prod.fly.dev/api/v1/health | jq -r '.status')
    
    if (( $(echo "$RESPONSE_TIME > 0.25" | bc -l) )); then
        echo "🚨 ALERT: Response time ${RESPONSE_TIME}s exceeds 250ms threshold"
        # Trigger automatic scale-out
        flyctl scale count 2 --app prismatic-prod
    fi
    
    if [[ "$HEALTH_STATUS" != "ok" ]]; then
        echo "🚨 ALERT: Health status: $HEALTH_STATUS"
        # Trigger health investigation
        just emergency
    fi
    
    sleep 30
done
```

---

## 🎯 DECISION MATRICES

### Integration Recovery Decision Matrix

| Conflict Files | Worktree Status | Action |
|----------------|-----------------|--------|
| 1-5 | Clean | Manual resolution |
| 6-20 | Clean | Stash + branch rescue |
| 21-50 | Clean | Worktree evacuation |
| >50 | Any | Emergency escalation |
| Any | Corrupted | Full worktree rebuild |

### Production Rollback Decision Matrix

| Issue Severity | Response Time Degradation | Error Rate | Action |
|----------------|---------------------------|------------|--------|
| P0 (Critical) | Any | >1% | Immediate rollback |
| P1 (High) | >250ms | >5% | Rollback + investigation |
| P2 (Medium) | >500ms | >10% | Scale + monitoring |
| P3 (Low) | >1000ms | >25% | Monitor only |

### Emergency Bypass Authorization Matrix

| Scenario | Authorization Required | Audit Level |
|----------|----------------------|-------------|
| Production outage | Any team member | Full audit + incident report |
| Critical security issue | Security team | Full audit + retrospective |
| Customer-impacting bug | Product owner | Standard audit |
| Non-critical issue | **FORBIDDEN** | N/A |

---

## 📞 EMERGENCY CONTACTS

### Internal Escalation
- **Platform Owner**: [Contact info]
- **Security Team**: [Contact info]  
- **Database Team**: [Contact info]

### External Services
- **Fly.io Support**: support@fly.io
- **PostgreSQL Emergency**: [Provider support]
- **Redis Emergency**: [Provider support]

---

## 🔍 POST-INCIDENT PROCEDURES

### Mandatory Actions (Within 24 hours)
1. **Incident documentation**: Create GitLab issue with `incident` label
2. **Root cause analysis**: Document timeline and contributing factors
3. **Recovery validation**: Verify all systems restored to expected state
4. **Process improvement**: Identify prevention opportunities

### Recovery Verification Checklist
- [ ] Production health score >90
- [ ] All smoke tests passing
- [ ] Error rates <1% baseline
- [ ] Response times <250ms
- [ ] All critical features functional
- [ ] Database consistency verified
- [ ] No emergency overrides active

---

**REMEMBER**: Emergency procedures are for true emergencies only. When in doubt, follow normal processes and escalate through proper channels.