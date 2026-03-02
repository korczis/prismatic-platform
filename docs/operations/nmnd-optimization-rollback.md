# NMND Performance Optimization - Emergency Rollback Procedures

## Emergency Contact Information

**CRITICAL ALERT**: If NMND optimizations cause production issues

- **Primary On-Call**: DevOps Team (+1-XXX-XXX-XXXX)
- **Secondary On-Call**: Engineering Lead (+1-XXX-XXX-XXXX)
- **Escalation**: CTO (+1-XXX-XXX-XXXX)

## Quick Rollback Commands

### IMMEDIATE EMERGENCY ROLLBACK (< 5 minutes)

```bash
# 1. DISABLE OPTIMIZATIONS IMMEDIATELY
export NMND_OPTIMIZATION_ENABLED=false

# 2. REVERT TO STANDARD NMND
export USE_STANDARD_NMND=true

# 3. BYPASS OPTIMIZED HOOKS
export NMND_BYPASS_OPTIMIZATION=true

# 4. VERIFY SYSTEM FUNCTIONAL
mix nmnd --ci --scope apps/ --timeout 120

# 5. RESTART CI/CD RUNNERS
gitlab-runner restart  # or equivalent for your CI system
```

## Rollback Scenarios and Procedures

### Scenario 1: Performance Degradation

**Symptoms**:
- Speedup factor < 5x
- Scan times > 60s in CI
- Frequent timeouts

**Immediate Actions**:
```bash
# Fallback to standard scanning
mix nmnd --ci --scope apps/

# Check if issue persists
if [ $? -eq 0 ]; then
  echo "Standard NMND working - optimization issue confirmed"
  # Proceed with optimization rollback
else
  echo "Issue in standard NMND too - different problem"
  # Escalate to engineering team
fi
```

**Rollback Steps**:
1. Disable pattern cache: `export NMND_PATTERN_CACHE_ENABLED=false`
2. Reduce concurrency: `export NMND_MAX_CONCURRENCY=4`
3. Test: `mix nmnd.optimized --ci --scope apps/ --disable-cache`
4. If still failing: Full rollback to standard NMND

### Scenario 2: Memory Issues / OOM

**Symptoms**:
- CI runners crashing with OOM
- Memory usage > system limits
- Kubernetes pods getting killed

**Immediate Actions**:
```bash
# Reduce memory footprint immediately
export NMND_MEMORY_LIMIT_MB=512
export NMND_MAX_CONCURRENCY=2
export NMND_PATTERN_CACHE_ENABLED=false

# Test with minimal resources
mix nmnd.optimized --ci --scope apps/ --memory-limit 512 --concurrency 2 --disable-cache

# If still failing - full rollback
if [ $? -ne 0 ]; then
  export NMND_OPTIMIZATION_ENABLED=false
  mix nmnd --ci --scope apps/
fi
```

**Recovery Steps**:
1. Monitor system memory: `free -h` / `kubectl top nodes`
2. Scale down concurrent processes
3. Test incrementally with increased limits
4. Re-enable optimizations gradually

### Scenario 3: CI/CD Pipeline Failures

**Symptoms**:
- All CI pipelines failing
- NMND-related error messages
- Timeout errors in logs

**Immediate Actions**:
```bash
# Revert CI configuration immediately
git checkout HEAD~1 -- .githooks/pre-commit
git checkout HEAD~1 -- .gitlab-ci/scripts/quality-unified.sh

# Commit emergency revert
git add .githooks/pre-commit .gitlab-ci/scripts/quality-unified.sh
git commit -m "EMERGENCY: Revert NMND optimizations - CI failing"
git push origin main

# Restart failed pipelines
gitlab-ci retry  # or trigger new pipeline
```

### Scenario 4: Cache Corruption

**Symptoms**:
- Cache hit rate 0%
- Inconsistent scan results
- Performance worse than standard

**Immediate Actions**:
```bash
# Clear corrupted cache
rm -rf /tmp/nmnd_pattern_cache_*
export NMND_PATTERN_CACHE_ENABLED=false

# Verify standard operation
mix nmnd.optimized --ci --scope apps/ --disable-cache

# If cache was the issue, rebuild
mix nmnd.optimized --warm-cache
export NMND_PATTERN_CACHE_ENABLED=true
```

## File-Level Rollback Procedures

### 1. Pre-Commit Hook Rollback

```bash
# Backup current hook
cp .githooks/pre-commit .githooks/pre-commit.optimized.backup

# Revert to previous version
git show HEAD~1:.githooks/pre-commit > .githooks/pre-commit

# OR restore from backup if available
cp .githooks/pre-commit.original .githooks/pre-commit

# Test immediately
.githooks/pre-commit  # Should pass without NMND optimization
```

### 2. GitLab CI Script Rollback

```bash
# Backup current script
cp .gitlab-ci/scripts/quality-unified.sh .gitlab-ci/scripts/quality-unified.sh.optimized.backup

# Revert CI script
git show HEAD~1:.gitlab-ci/scripts/quality-unified.sh > .gitlab-ci/scripts/quality-unified.sh

# Commit and push immediately
git add .gitlab-ci/scripts/quality-unified.sh
git commit -m "EMERGENCY: Revert quality-unified.sh to remove NMND optimizations"
git push origin main
```

### 3. Configuration Rollback

```bash
# Remove optimization configurations
rm config/nmnd_telemetry.exs
rm config/nmnd_monitoring.yml

# Revert mix.exs if dependencies were added
git checkout HEAD~1 -- mix.exs mix.lock

# Remove optimization code files
rm -rf lib/mix/tasks/nmnd/optimized.ex
rm -rf lib/prismatic/performance/

# Commit removal
git add -A
git commit -m "EMERGENCY: Remove NMND optimization files"
git push origin main
```

## Verification Procedures

### After Emergency Rollback

```bash
# 1. Verify standard NMND works
mix nmnd --ci --scope apps/
echo "Standard NMND exit code: $?"

# 2. Test CI pipeline
# Trigger a test pipeline or commit

# 3. Check system resources
free -h
ps aux | grep mix
```

### After Gradual Rollback

```bash
# 1. Performance comparison
time mix nmnd --ci --scope apps/
# Should be slower but stable

# 2. Memory usage check
# Should be lower and stable

# 3. CI/CD integration test
# Create test commit and verify pipeline
```

## Communication Procedures

### Incident Declaration

When rolling back NMND optimizations:

1. **Declare Incident** (via incident management system)
   - Title: "NMND Performance Optimization Rollback"
   - Severity: Based on impact (Critical if CI/CD down)
   - ETA: 15 minutes for emergency rollback

2. **Notify Stakeholders**
   ```
   Subject: [INCIDENT] NMND Optimization Emergency Rollback in Progress

   We are experiencing issues with NMND performance optimizations
   and are implementing an emergency rollback to standard scanning.

   Impact: CI/CD pipeline performance may be reduced temporarily
   ETA: System restored within 15 minutes
   Updates: Every 15 minutes until resolved

   Incident Commander: [Name]
   ```

3. **Status Updates**
   - Every 15 minutes during rollback
   - Immediate update when resolved
   - Post-incident review scheduled

### Post-Rollback Communication

```
Subject: [RESOLVED] NMND Optimization Rollback Complete

The NMND performance optimization rollback has been completed successfully.

Status: CI/CD pipeline operating normally with standard scanning
Performance: Reverted to pre-optimization performance levels
Next Steps: Engineering team investigating root cause

Post-Incident Review: Scheduled for [Date/Time]
```

## Recovery Planning

### Immediate Post-Rollback (0-2 hours)

1. **System Monitoring**
   - Verify CI/CD stability
   - Monitor resource usage
   - Check error rates

2. **Data Collection**
   - Collect logs from failed optimizations
   - Export telemetry data
   - Document timeline of events

3. **Initial Assessment**
   - Determine root cause category
   - Assess impact scope
   - Plan investigation approach

### Short-term Recovery (2-24 hours)

1. **Root Cause Analysis**
   - Analyze logs and telemetry
   - Reproduce issue in development
   - Identify fix requirements

2. **Fix Development**
   - Implement fixes for identified issues
   - Test thoroughly in isolated environment
   - Prepare deployment plan

3. **Testing and Validation**
   - Comprehensive testing of fixes
   - Performance regression testing
   - Load testing with realistic data

### Long-term Recovery (1-7 days)

1. **Staged Re-deployment**
   - Deploy fixes to development
   - Validate in staging environment
   - Gradual production rollout

2. **Enhanced Monitoring**
   - Additional alerting rules
   - Performance baseline updates
   - Improved telemetry coverage

3. **Process Improvements**
   - Update deployment procedures
   - Enhance testing protocols
   - Document lessons learned

## Prevention Measures

### Pre-Deployment Checklist

- [ ] Comprehensive performance testing
- [ ] Memory usage validation
- [ ] CI/CD integration testing
- [ ] Rollback procedures tested
- [ ] Monitoring and alerting verified
- [ ] Emergency contacts updated

### Deployment Safety Measures

- [ ] Feature flags for optimization components
- [ ] Gradual rollout capability
- [ ] Automatic rollback triggers
- [ ] Performance regression detection
- [ ] Resource usage monitoring

### Ongoing Monitoring

- [ ] Daily performance health checks
- [ ] Weekly performance trending
- [ ] Monthly capacity planning review
- [ ] Quarterly rollback procedure drills

## Emergency Contacts and Resources

### Technical Contacts

- **DevOps Engineer**: [Name] - [Phone] - [Email]
- **Engineering Lead**: [Name] - [Phone] - [Email]
- **System Administrator**: [Name] - [Phone] - [Email]

### Critical Resources

- **Monitoring Dashboard**: `http://monitoring.company.com/nmnd`
- **Incident Management**: `https://incident.company.com`
- **CI/CD System**: `https://gitlab.company.com`
- **Documentation**: `https://docs.company.com/nmnd`

### External Contacts

- **Cloud Provider Support**: [Phone/Ticket System]
- **Hosting Provider**: [Emergency Contact]
- **CDN Provider**: [Support Contact]

---

**CRITICAL REMINDER**: This document contains emergency procedures.
Keep it accessible and regularly test the rollback procedures.

**Last Updated**: 2026-03-02
**Version**: 1.0.0
**Owner**: DevOps Team