# Batch Template
## Standardized Format for Hygiene Improvement PRs

**Template Version:** 1.0.0
**Last Updated:** 2025-10-19
**Purpose:** Standardize hygiene improvement batch PRs for consistent quality and review

---

## PR Title Format

```
[Hygiene] Batch {BATCH_ID}: {SHORT_DESCRIPTION} ({FILES_COUNT} files, {VIOLATIONS_COUNT} violations)
```

**Examples:**
- `[Hygiene] Batch B1-1: API Controllers String.to_atom fixes (8 files, 15 violations)`
- `[Hygiene] Batch B2-3: Client Adapter Process.sleep removal (10 files, 30 violations)`

---

## PR Description Template

```markdown
## Batch Information

**Batch ID:** {BATCH_ID}
**Tier:** {TIER_NAME} (Priority Tier {TIER_NUMBER})
**Week:** {WEEK_NUMBER}
**Violation Type:** {VIOLATION_TYPE}
**Files Changed:** {FILES_COUNT}
**Violations Resolved:** {VIOLATIONS_COUNT}

**Related Documents:**
- [Rollout Strategy](./ROLLOUT_QUARTERMASTER_STRATEGY.md)
- [Next Rollout Plan](./NEXT_ROLLOUT_PLAN.md)
- [Hygiene Rollup](../reports/HYGIENE_ROLLUP.md)

---

## Objective

{One paragraph describing the goal of this batch and why it's important}

---

## Changes Summary

### Modules Modified

| Module | Violations Fixed | Risk Level | Changes |
|--------|------------------|------------|---------|
| {Module 1} | {Count} | {HIGH/MEDIUM/LOW} | {Brief description} |
| {Module 2} | {Count} | {HIGH/MEDIUM/LOW} | {Brief description} |
| ... | ... | ... | ... |

**Total:** {FILES_COUNT} files, {VIOLATIONS_COUNT} violations resolved

---

## Implementation Approach

### Pattern Replaced

**Before (Unsafe):**
```elixir
{Code snippet showing the problematic pattern}
```

**After (Safe):**
```elixir
{Code snippet showing the safe replacement pattern}
```

### Whitelist Strategy

{Describe the whitelist approach used, if applicable}

**Whitelisted Values:**
```elixir
{List the explicitly allowed values/atoms}
```

---

## Risk Assessment

### Technical Risks

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| {Risk 1} | {LOW/MEDIUM/HIGH} | {LOW/MEDIUM/HIGH/CRITICAL} | {Mitigation strategy} |
| {Risk 2} | {LOW/MEDIUM/HIGH} | {LOW/MEDIUM/HIGH/CRITICAL} | {Mitigation strategy} |

### Business Impact

- **User-Facing Changes:** {YES/NO - describe if YES}
- **API Compatibility:** {MAINTAINED/BREAKING - describe if BREAKING}
- **Performance Impact:** {POSITIVE/NEUTRAL/NEGATIVE - quantify}
- **Security Posture:** {IMPROVED/NEUTRAL/DEGRADED}

---

## Testing

### Test Coverage

**Unit Tests:**
- [ ] All modified modules have unit test coverage
- [ ] New test cases for valid inputs
- [ ] New test cases for invalid inputs (error handling)
- [ ] Edge case testing (nil, empty, boundaries)
- [ ] Concurrent access testing (if applicable)

**Integration Tests:**
- [ ] End-to-end workflow testing
- [ ] API integration tests (if applicable)
- [ ] LiveView integration tests (if applicable)
- [ ] Cross-module interaction tests

**Performance Tests:**
- [ ] Baseline measurements captured
- [ ] Post-change benchmarks completed
- [ ] Memory profiling conducted
- [ ] Load testing performed (for critical paths)

### Test Results

**Test Suite Status:**
```
mix test
{Paste test results summary}
```

**Quality Gates:**
```
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
{Paste results}
```

---

## Performance Metrics

### Before/After Comparison

| Metric | Before | After | Delta | Status |
|--------|--------|-------|-------|--------|
| Test Suite Duration | {X}s | {Y}s | {+/-Z%} | {/ /L} |
| Memory Usage (avg) | {X}MB | {Y}MB | {+/-Z%} | {/ /L} |
| API Response Time (P95) | {X}ms | {Y}ms | {+/-Z%} | {/ /L} |
| Compilation Time | {X}s | {Y}s | {+/-Z%} | {/ /L} |

**Legend:**
-  Within acceptable range (< 5% increase)
-   Borderline (5-10% increase) - needs monitoring
- L Exceeds threshold (> 10% increase) - needs investigation

---

## Quality Gate Scores

### Before

```
Quality Gate Score: {XX}/100
- Memory Safety: {XX}/100
- Timing Patterns: {XX}/100
- Guard Functions: {XX}/100
- TODO Management: {XX}/100
- Compilation: {XX}/100
```

### After

```
Quality Gate Score: {YY}/100
- Memory Safety: {YY}/100 (+{Z})
- Timing Patterns: {YY}/100 (+{Z})
- Guard Functions: {YY}/100 (+{Z})
- TODO Management: {YY}/100 (+{Z})
- Compilation: {YY}/100 (+{Z})
```

**Improvement:** +{Z} points overall

---

## Manual Testing Checklist

**Functional Testing:**
- [ ] All affected features tested manually
- [ ] User workflows verified
- [ ] Error handling tested
- [ ] Edge cases validated

**Cross-Browser Testing (if web UI affected):**
- [ ] Chrome
- [ ] Firefox
- [ ] Safari
- [ ] Edge

**Deployment Testing:**
- [ ] Deployed to staging
- [ ] Smoke tests passed
- [ ] Monitoring alerts configured
- [ ] Rollback procedure validated

---

## Breaking Changes

{If there are breaking changes, list them here. Otherwise, state "No breaking changes."}

**Migration Required:** {YES/NO}

{If YES, provide migration instructions}

---

## Rollback Plan

### Rollback Triggers

- [ ] Memory usage increases > {THRESHOLD}%
- [ ] Error rate increases > {THRESHOLD}%
- [ ] Performance degradation > {THRESHOLD}%
- [ ] Production incident attributed to this batch
- [ ] Critical bug discovered

### Rollback Procedure

1. **Detect Issue:**
   - Automated alerts trigger
   - Manual observation
   - User reports

2. **Decision:**
   - Review metrics and logs
   - Consult with team lead
   - Make rollback decision within {X} hours

3. **Execute Rollback:**
   ```bash
   git revert {COMMIT_SHA}
   git push origin main
   # Deploy rollback to staging first
   # Validate rollback
   # Deploy rollback to production
   ```

4. **Validate:**
   - Confirm metrics return to baseline
   - Verify issue resolved
   - Monitor for {X} hours

5. **Post-Mortem:**
   - Document root cause
   - Plan remediation
   - Schedule retry

**Rollback SLA:** {X} minutes from detection to production deployment

---

## Deployment Plan

### Staging Deployment

**Date/Time:** {YYYY-MM-DD HH:MM UTC}
**Duration:** {X} hours monitoring period
**Success Criteria:**
- [ ] All tests pass in staging
- [ ] Manual testing complete
- [ ] No errors in staging logs
- [ ] Performance within acceptable range

### Production Deployment

**Date/Time:** {YYYY-MM-DD HH:MM UTC}
**Deployment Strategy:** {Standard/Canary/Blue-Green}
**Monitoring Duration:** {X} hours intensive monitoring

**Canary Deployment (if applicable):**
1. Deploy to 10% of instances ’ Monitor 2 hours
2. Deploy to 50% of instances ’ Monitor 2 hours
3. Deploy to 100% of instances ’ Monitor 24 hours

---

## Documentation Updates

**Files Updated:**
- [ ] HYGIENE_ROLLUP.md (update progress)
- [ ] NEXT_ROLLOUT_PLAN.md (mark batch complete)
- [ ] ADRs (if architectural decisions made)
- [ ] API documentation (if API changes)
- [ ] User documentation (if user-facing changes)

---

## Review Checklist

### Code Review

**Required Reviewers:** {N} minimum (recommend 2+)

**Review Focus Areas:**
- [ ] Code correctness and completeness
- [ ] Whitelist completeness (no valid cases missed)
- [ ] Error handling robustness
- [ ] Test coverage adequacy
- [ ] Performance impact acceptability
- [ ] Security implications reviewed
- [ ] Documentation clarity

### Architecture Review

{If applicable - for batches touching core infrastructure}

**Reviewer:** {Architecture team member}
**Focus:** {Architectural concerns specific to this batch}

### Security Review

{If applicable - for batches touching auth/security/API}

**Reviewer:** {Security team member}
**Focus:** {Security concerns specific to this batch}

---

## Acceptance Criteria

### Mandatory (Must Pass)

- [ ] All {VIOLATIONS_COUNT} violations resolved
- [ ] Zero compilation warnings
- [ ] All existing tests passing
- [ ] New test coverage for changes
- [ ] Credo strict mode passes
- [ ] Quality gates score e 95
- [ ] Code review approved by {N}+ engineers
- [ ] No breaking changes (or properly documented/migrated)

### Performance (Must Measure)

- [ ] Test suite duration delta < +5%
- [ ] Memory usage delta < +3%
- [ ] API response time delta < +2% (if applicable)
- [ ] Zero new process leaks detected

### Process (Must Complete)

- [ ] Staging deployment successful
- [ ] Manual testing complete
- [ ] Documentation updated
- [ ] Rollback plan validated
- [ ] Post-deployment monitoring plan confirmed

---

## Timeline

| Phase | Date | Responsible | Status |
|-------|------|-------------|--------|
| Implementation | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |
| Testing | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |
| Code Review | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |
| Staging Deploy | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |
| Production Deploy | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |
| Post-Deploy Monitoring | {YYYY-MM-DD} | {Name} | {TODO/IN_PROGRESS/DONE} |

---

## Communication

### Stakeholder Notification

**Before Deployment:**
- [ ] Engineering team notified (Slack/Email)
- [ ] Deployment calendar updated
- [ ] On-call engineer briefed

**After Deployment:**
- [ ] Success confirmation sent
- [ ] Metrics shared with team
- [ ] HYGIENE_ROLLUP.md updated

### Incident Communication

{If rollback required}
- [ ] Immediate Slack notification
- [ ] Incident ticket created
- [ ] Post-mortem scheduled
- [ ] Stakeholders notified

---

## Lessons Learned

{To be filled out after batch completion}

### What Went Well

1. {Item 1}
2. {Item 2}
3. ...

### What Could Be Improved

1. {Item 1}
2. {Item 2}
3. ...

### Action Items for Next Batch

1. {Action item 1}
2. {Action item 2}
3. ...

---

## Appendix

### Detailed File Changes

{Optional: Link to detailed change analysis or paste summary}

### Performance Profiling Data

{Optional: Link to profiling results or attach screenshots}

### Test Coverage Report

{Optional: Link to coverage report or paste summary}

---

## Sign-Off

**Implementer:** {Name} - {Date}
**Code Reviewers:** {Name1}, {Name2} - {Date}
**QA:** {Name} - {Date}
**Architecture Review:** {Name} - {Date} (if applicable)
**Security Review:** {Name} - {Date} (if applicable)
**Deployment:** {Name} - {Date}

---

**Batch Status:** {PLANNED/IN_PROGRESS/COMPLETE/ROLLED_BACK}
**Quality Gate:** {PASSED/FAILED}
**Overall Assessment:** {SUCCESS/PARTIAL_SUCCESS/NEEDS_RETRY}

```

---

## Usage Instructions

### How to Use This Template

1. **Copy Template:** Copy this entire template to your PR description
2. **Fill Placeholders:** Replace all `{PLACEHOLDER}` values with actual data
3. **Remove Unused Sections:** Delete sections not applicable to your batch
4. **Check Boxes:** Use PR description to track progress
5. **Update Continuously:** Keep PR description updated as work progresses

### Placeholder Reference

| Placeholder | Description | Example |
|-------------|-------------|---------|
| `{BATCH_ID}` | Batch identifier | `B1-1` |
| `{SHORT_DESCRIPTION}` | Brief batch description | `API Controllers String.to_atom fixes` |
| `{FILES_COUNT}` | Number of files changed | `8` |
| `{VIOLATIONS_COUNT}` | Number of violations fixed | `15` |
| `{TIER_NAME}` | Tier descriptive name | `Critical Memory Safety` |
| `{TIER_NUMBER}` | Tier number | `1` |
| `{WEEK_NUMBER}` | Week in rollout schedule | `1` |
| `{VIOLATION_TYPE}` | Type of violation | `String.to_atom` |
| `{Module X}` | Module name | `PrismaticWeb.Controllers.ChartDataController` |
| `{Count}` | Violation count per module | `5` |
| `{XX}`, `{YY}`, `{Z}` | Metric values | `85`, `92`, `+7` |
| `{THRESHOLD}` | Threshold percentage | `5` |
| `{X}` | Time duration | `2` |
| `{YYYY-MM-DD}` | Date | `2025-10-23` |
| `{HH:MM UTC}` | Time in UTC | `14:00 UTC` |
| `{N}` | Number | `2` |
| `{Name}` | Person's name | `John Doe` |

### Best Practices

1. **Be Specific:** Provide concrete examples, not generic statements
2. **Quantify Everything:** Use numbers for metrics, counts, percentages
3. **Link Liberally:** Link to related docs, issues, commits
4. **Update Progress:** Check off boxes as you complete tasks
5. **Document Decisions:** Explain *why* choices were made
6. **Capture Learnings:** Record insights for future batches

### Quality Checklist for PR Description

Before submitting your PR, verify:
- [ ] All placeholders replaced with actual values
- [ ] All mandatory sections completed
- [ ] Test results pasted and current
- [ ] Performance metrics included
- [ ] Risk assessment thorough
- [ ] Rollback plan specific and actionable
- [ ] Timeline realistic and detailed
- [ ] Acceptance criteria clear and measurable

---

## Example PR (Reference)

See: `[Hygiene] Batch B1-1: API Controllers String.to_atom fixes (8 files, 15 violations)` (PR #1234)

**Good Example Highlights:**
- Comprehensive testing section with actual results
- Detailed performance comparison table
- Clear risk assessment with specific mitigations
- Actionable rollback procedure
- Lessons learned section filled out post-completion

---

**Template Status:** ACTIVE
**Maintained By:** Rollout Quartermaster Agent
**Feedback:** Please submit improvements via PR or Slack #prismatic-hygiene-rollout
