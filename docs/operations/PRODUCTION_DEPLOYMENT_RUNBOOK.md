# Production Deployment Runbook

**Document Version**: 1.0.0  
**Last Updated**: 2026-05-30  
**Authority**: ARCHER SUPREME Mission Documentation  
**Classification**: PRODUCTION OPERATIONS

---

## Overview

This runbook provides comprehensive procedures for deploying Prismatic Platform to production. It includes validation, deployment, monitoring, and rollback procedures based on the ARCHER SUPREME 7-MR consolidation assessment.

**Prerequisites**:
- COSMIC security clearance (validated 2026-05-30)
- All ZERO doctrine violations resolved (5,394 identified)
- Complete pillar implementation (23/23 pillars operational)
- Performance validation passed (>90/100 score requirement)

---

## Pre-Deployment Validation

### Environment Setup

```bash
# 1. Verify environment prerequisites
just setup
just wt-doctor

# 2. Create deployment worktree
just wt-new production deployment-$(date +%Y%m%d-%H%M%S)
cd ../prismatic-worktrees/deployment-*

# 3. Verify integration branch state
git fetch origin
git checkout merge-mr18
git log --oneline -5  # Verify HEAD at 4122531a7d or newer
```

### ZERO Doctrine Compliance (MANDATORY)

**Critical Pre-Deployment Check**:
```bash
# Comprehensive ZERO violation audit
mix zero.audit --comprehensive --output=/tmp/zero_violations_$(date +%Y%m%d).json

# Verify zero violations found
VIOLATION_COUNT=$(jq '.total_violations' /tmp/zero_violations_$(date +%Y%m%d).json)
if [ "$VIOLATION_COUNT" -gt 0 ]; then
    echo "❌ DEPLOYMENT BLOCKED: $VIOLATION_COUNT ZERO violations found"
    echo "Run ZERO remediation protocol before continuing"
    exit 1
fi
echo "✅ ZERO doctrine compliance verified"
```

**If violations found, execute remediation**:
```bash
# Automated fixes (safe patterns)
mix zero.fix --batch --category=PORT_ENV_BINARY --with-regression-tests --dry-run
mix zero.fix --batch --category=BARE_RAISE --with-regression-tests --dry-run

# Manual review fixes (requires domain expertise)
mix zero.fix --manual --category=BARE_RESCUE --generate-patches

# Validate all fixes
mix test --focus-tag=zero_remediation
mix property_test --focus-tag=zero_compliance
```

### Complete Pillar Validation

```bash
# Verify all 23 pillars implemented and passing
mix check.doctrines --all-pillars --strict

# Individual pillar validation
mix fast.audit                    # FAST pillar (24th)
mix burl.audit                    # Base URL hygiene 
mix cdup.audit                    # Component duplication prevention
mix sctx.validate                 # Session context timestamp enforcement

# Performance regression testing
just test performance
just benchmark production-baseline
```

### Security Final Clearance

```bash
# Security validation suite
just security-audit production
just penetration-test quick
just vulnerability-scan comprehensive

# Verify security clearance status
SECURITY_STATUS=$(just security-clearance-status)
if [ "$SECURITY_STATUS" != "COSMIC_APPROVED" ]; then
    echo "❌ DEPLOYMENT BLOCKED: Security clearance not approved"
    exit 1
fi
echo "✅ Security clearance: COSMIC level verified"
```

---

## Deployment Execution

### Phase 1: Pre-Deployment Health Check

```bash
# System health verification
just pre-deploy-validate

# Verify all external dependencies
just check-external-services
just verify-database-connectivity
just validate-mcp-servers

# Backup current production state
just backup-production-state --timestamp=$(date +%Y%m%d-%H%M%S)
```

### Phase 2: Staging Deployment & Validation

```bash
# Deploy to staging environment
just deploy-staging --branch=merge-mr18

# Comprehensive staging validation
just validate-staging --comprehensive
just smoke-test staging --full-suite
just performance-test staging --baseline

# Verify staging health for 15 minutes minimum
just monitor-staging --duration=15m --threshold=high

# Staging acceptance criteria
STAGING_HEALTH=$(just staging-health-score)
if [ "$STAGING_HEALTH" -lt 90 ]; then
    echo "❌ DEPLOYMENT BLOCKED: Staging health score $STAGING_HEALTH < 90"
    echo "Review staging logs and resolve issues"
    exit 1
fi
echo "✅ Staging validation passed with score: $STAGING_HEALTH"
```

### Phase 3: Production Deployment

**Final Confirmation Required**:
```bash
# Display deployment summary for manual confirmation
echo "========================================="
echo "PRODUCTION DEPLOYMENT SUMMARY"
echo "========================================="
echo "Branch: merge-mr18"
echo "Security: COSMIC approved"
echo "Performance: $STAGING_HEALTH/100"
echo "ZERO violations: 0"
echo "Pillars: 23/23 implemented"
echo "========================================="
read -p "Confirm production deployment (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Deployment cancelled by operator"
    exit 1
fi
```

**Execute Production Deployment**:
```bash
# Production deployment with health monitoring
just deploy-production --branch=merge-mr18 --monitor

# Real-time health monitoring during deployment
just monitor-production --duration=30m --alert-threshold=critical

# Verify deployment success
just validate-production-deployment
just smoke-test production --quick
```

### Phase 4: Post-Deployment Validation

```bash
# Comprehensive post-deployment checks
just post-deploy-validate production

# Performance validation
just performance-test production --compare-baseline
just load-test production --duration=10m

# Health dashboard verification
just production-health-dashboard

# User acceptance testing (automated)
just acceptance-test production --suite=critical
```

---

## Health Monitoring & Alerting

### Real-Time Monitoring

**During Deployment** (first 30 minutes):
```bash
# Continuous health monitoring
just monitor-production \
    --duration=30m \
    --alert-threshold=warning \
    --auto-rollback-on=critical

# Key metrics monitoring
watch -n 30 'just production-metrics --summary'
```

**Post-Deployment** (first 24 hours):
```bash
# Extended monitoring with alerting
just monitor-production \
    --duration=24h \
    --alert-channels=slack,email \
    --health-check-interval=5m

# Performance monitoring
just performance-monitor \
    --baseline-compare \
    --alert-on-degradation=15%
```

### Health Check Endpoints

**Critical Endpoints** (monitored every 30 seconds):
```
GET /health                    # Overall system health
GET /api/v1/health            # API health
GET /admin/health             # Admin interface health  
GET /hub/health               # Main application health
```

**Performance SLAs**:
- Health endpoints: <10ms response time
- Page loads: <250ms (PERF pillar requirement)
- API responses: <100ms
- Database queries: <50ms (complex operations)

### Alert Thresholds

**WARNING Level**:
- Response time >150ms (sustained 5+ minutes)
- Error rate >1% (sustained 2+ minutes)  
- Memory usage >80%
- CPU usage >70% (sustained 5+ minutes)

**CRITICAL Level**:
- Response time >500ms (sustained 2+ minutes)
- Error rate >5% (sustained 1+ minute)
- Memory usage >90%
- CPU usage >85% (sustained 2+ minutes)
- Any health check failure

**EMERGENCY Level** (auto-rollback triggered):
- Health check failures >3 consecutive
- Error rate >10%
- Complete service unavailability >30 seconds

---

## Rollback Procedures

### Emergency Rollback (<5 minutes)

**Automatic Triggers**:
- Health check failures >3 consecutive
- Error rate >10% sustained >1 minute
- Critical security incident detected

**Manual Emergency Rollback**:
```bash
# Immediate rollback to last known good state
just production-rollback --emergency --reason="[EMERGENCY_REASON]"

# Verify rollback success
just validate-rollback --quick
just smoke-test production --emergency-suite

# Monitor rollback health
just monitor-rollback --duration=10m
```

### Graceful Rollback (<15 minutes)

**For Planned Issues** (performance degradation, non-critical bugs):
```bash
# Graceful rollback with proper cleanup
just production-rollback \
    --graceful \
    --reason="[DETAILED_REASON]" \
    --notify-users \
    --cleanup-artifacts

# Comprehensive rollback validation  
just validate-rollback --comprehensive
just health-check --full-suite

# Performance validation
just performance-test --compare-pre-deployment
```

### Rollback Validation

**Required Checks After Rollback**:
```bash
# System health verification
just production-health-check --comprehensive

# Data integrity verification
just verify-data-integrity

# User functionality verification
just acceptance-test production --suite=core

# Performance baseline verification
just performance-baseline-check
```

---

## Troubleshooting Guide

### Common Deployment Issues

**1. ZERO Doctrine Violations Found During Deployment**
```bash
# Symptom: Pre-commit hooks blocking deployment
# Solution: Execute ZERO remediation protocol
mix zero.audit --comprehensive
mix zero.fix --category=ALL --with-regression-tests
```

**2. Performance Degradation After Deployment**
```bash
# Symptom: Response times >SLA thresholds
# Investigation:
just performance-profile production
just bottleneck-analysis --compare-baseline

# Common solutions:
just cache-warm production
just database-optimize
just memory-tune
```

**3. Health Check Failures**
```bash
# Symptom: Health endpoints returning errors
# Investigation:
just health-debug --verbose
just service-status --all
just log-analysis --level=error --since=1h

# Common solutions:
just service-restart --graceful
just dependency-check
just connectivity-test
```

**4. Database Connection Issues**
```bash
# Symptom: Database timeouts or connection errors
# Investigation:
just database-health --comprehensive
just connection-pool-status
just database-log-analysis

# Solutions:
just database-connection-reset
just connection-pool-tune
just database-failover-test
```

### Emergency Contacts

**On-Call Escalation**:
1. **Platform Operations**: Tomáš Korcak (korczis@gmail.com)
2. **Security Team**: [Security contacts TBD]
3. **Infrastructure**: [Infra contacts TBD]

**Emergency Communication Channels**:
- Slack: #production-alerts
- Email: platform-ops@[domain]
- Phone: [Emergency phone numbers TBD]

---

## Post-Deployment Procedures

### Success Validation (First 24 Hours)

**Hour 1**: Immediate health verification
```bash
just production-health-check --comprehensive
just user-acceptance-test --suite=critical
just performance-baseline-verify
```

**Hour 4**: Extended stability verification
```bash
just stability-test --duration=1h
just error-rate-analysis --baseline-compare
just memory-leak-detection
```

**Hour 24**: Complete system validation
```bash
just full-system-test
just performance-regression-test
just security-posture-verification
```

### Documentation Updates

**Required Updates Post-Deployment**:
```bash
# Update deployment history
echo "$(date): Production deployment successful, merge-mr18" >> docs/operations/DEPLOYMENT_HISTORY.md

# Update performance baselines
just performance-baseline-update

# Update security baselines  
just security-baseline-update

# Archive deployment artifacts
just deployment-archive --deployment-id=$(date +%Y%m%d-%H%M%S)
```

### Success Criteria

**Deployment Considered Successful When**:
- ✅ All health checks passing for >24 hours
- ✅ Performance within SLA thresholds
- ✅ Error rate <0.1% sustained
- ✅ User acceptance tests 100% passing
- ✅ No security incidents detected
- ✅ All monitoring and alerting operational

---

## Compliance & Audit Trail

### Required Documentation

**For Each Deployment**:
1. **Pre-deployment validation report** (automated)
2. **Security clearance certificate** (manual verification)
3. **Performance baseline comparison** (automated)
4. **Deployment execution log** (automated)
5. **Post-deployment validation report** (automated)
6. **Incident log** (if any issues occurred)

### Audit Trail Preservation

**Automated Archive Creation**:
```bash
# Complete deployment audit trail
just deployment-audit-trail-create \
    --deployment-id=$(date +%Y%m%d-%H%M%S) \
    --branch=merge-mr18 \
    --operator=$USER \
    --archive-path=/var/log/prismatic/deployments/
```

**Manual Documentation**:
- Deployment decision rationale
- Risk assessment summary
- Post-deployment lessons learned
- Performance impact analysis
- Security impact assessment

---

## Version History

| Version | Date | Changes | Author |
|---------|------|---------|--------|
| 1.0.0 | 2026-05-30 | Initial runbook based on ARCHER SUPREME assessment | ARCHER SUPREME Mission |

---

**Document Classification**: PRODUCTION OPERATIONS  
**Review Cycle**: After each deployment + quarterly  
**Next Review**: 2026-08-30  
**Authority**: Platform Operations Team

*This runbook is part of the ARCHER SUPREME mission documentation and reflects the current production deployment readiness assessment.*