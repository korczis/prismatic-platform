# RELEASE_CHECKLIST.md - Production Release & Hotfix Guide

**Purpose**: Comprehensive checklist for safe production releases and rapid hotfix deployment.

**Last Updated**: 2025-10-19
**Maintained By**: Rollback Librarian

---

## Quick Navigation

- [Pre-Release Checklist](#pre-release-checklist)
- [Deployment Checklist](#deployment-checklist)
- [Post-Release Checklist](#post-release-checklist)
- [Hotfix Fast Path](#hotfix-fast-path)
- [Rollback Procedure](#rollback-procedure)

---

## Pre-Release Checklist

**Timeline**: 2-3 days before release

**Goal**: Ensure code is production-ready before deployment

### Code Quality (MANDATORY)

- [ ] **Zero Compilation Warnings**
  ```bash
  mix clean
  MIX_ENV=dev mix compile --warnings-as-errors --force
  MIX_ENV=test mix compile --warnings-as-errors --force
  MIX_ENV=prod mix compile --warnings-as-errors --force
  ```
  **Expected**: All commands succeed with zero warnings

- [ ] **Credo Strict Mode Passes**
  ```bash
  mix credo --strict
  ```
  **Expected**: No violations

- [ ] **Static Analysis Passes**
  ```bash
  mix hygiene.scan --strict
  ```
  **Expected**: Zero violations in all categories
  - Memory safety (String.to_atom): 0
  - Timing patterns (Process.sleep): 0
  - Guard functions (Decimal.*): 0
  - TODO format: 100% compliant

- [ ] **Quality Gates CI Passed**
  - Check GitHub Actions: All `quality-gates` jobs green
  - Verify all environments (dev/test/prod) compiled successfully
  - Confirm static analysis checks passed

### Test Suite (MANDATORY)

- [ ] **All Tests Pass**
  ```bash
  mix test
  ```
  **Expected**: 0 failures, 0 errors

- [ ] **Integration Tests Pass**
  ```bash
  mix test test/integration/
  ```
  **Expected**: All integration tests green

- [ ] **Property Tests Pass** (if applicable)
  ```bash
  mix test test/property/
  ```
  **Expected**: All property tests green

- [ ] **Test Coverage Acceptable**
  ```bash
  mix test --cover
  ```
  **Expected**: Coverage ≥ 80% (adjust based on project standards)

### Dependency Management

- [ ] **Dependencies Up to Date**
  ```bash
  mix hex.outdated
  ```
  **Action**: Update critical security patches, defer non-critical updates

- [ ] **Dependency Audit Clean**
  ```bash
  mix deps.audit
  ```
  **Expected**: No known vulnerabilities

- [ ] **Lock File Committed**
  ```bash
  git status mix.lock
  ```
  **Expected**: mix.lock up to date and committed

### Database Migrations

- [ ] **Migrations Reviewed**
  ```bash
  ls -la priv/repo/migrations/
  ```
  **Verify**: All new migrations reviewed by 2+ engineers

- [ ] **Migration Rollback Tested**
  ```bash
  # Test migration up/down cycle
  MIX_ENV=test mix ecto.rollback --step 1
  MIX_ENV=test mix ecto.migrate
  ```
  **Expected**: Clean rollback and re-migration

- [ ] **Migration Performance Tested**
  - Large table migrations tested on staging data
  - Downtime estimate documented (if any)
  - Concurrent index creation used (if PostgreSQL)

### Documentation

- [ ] **CHANGELOG.md Updated**
  - New features listed
  - Bug fixes documented
  - Breaking changes highlighted
  - Migration notes included

- [ ] **API Documentation Current**
  ```bash
  mix docs
  ```
  **Verify**: Generated docs match current API

- [ ] **README.md Accurate**
  - Installation steps current
  - Configuration examples work
  - Deployment instructions updated

- [ ] **ADRs Written** (for significant changes)
  - Architecture decision records in `docs/ADR/`
  - Rationale documented
  - Alternatives considered listed

### Configuration

- [ ] **Environment Variables Documented**
  - `.env.example` updated
  - Production config documented
  - Secrets rotation plan (if needed)

- [ ] **Feature Flags Configured**
  - New features behind flags (if applicable)
  - Rollout plan documented
  - Rollback capability verified

- [ ] **Resource Limits Reviewed**
  - Database connection pools sized
  - HTTP timeouts configured
  - Memory limits appropriate

### Security

- [ ] **Security Audit Complete**
  ```bash
  mix security.audit  # If available
  ```
  **Review**: No new vulnerabilities introduced

- [ ] **Secrets Management Verified**
  - No secrets in source code
  - Environment variables properly scoped
  - Secret rotation plan (if applicable)

- [ ] **Authentication/Authorization Tested**
  - Login flow tested
  - Permission checks verified
  - Token expiration tested

### Communication

- [ ] **Release Notes Drafted**
  - User-facing changes documented
  - Technical details for developers
  - Known issues listed

- [ ] **Stakeholders Notified**
  - Product team informed of features
  - Support team briefed on changes
  - On-call engineer identified

- [ ] **Maintenance Window Scheduled** (if needed)
  - Downtime window communicated
  - Users notified (email, banner)
  - Rollback plan confirmed

---

## Deployment Checklist

**Timeline**: Day of release

**Goal**: Safely deploy to production with monitoring

### Pre-Deployment

- [ ] **Backup Database**
  ```bash
  # Production database backup
  fly postgres backup create --app prismatic-postgres
  # Or your backup mechanism
  ```
  **Verify**: Backup completed successfully, size reasonable

- [ ] **Snapshot Current State**
  ```bash
  # Tag current production version
  git tag -a v$(cat VERSION)-pre-release -m "Pre-release snapshot"
  git push origin v$(cat VERSION)-pre-release
  ```

- [ ] **Deployment Checklist Review**
  - Runbook reviewed by 2+ engineers
  - Rollback procedure confirmed
  - On-call rotation confirmed

- [ ] **Monitoring Baselines Captured**
  - Screenshot current metrics (Grafana)
  - Note baseline request rate, latency, error rate
  - Alert thresholds reviewed

### Deployment Steps

- [ ] **Deploy to Staging First**
  ```bash
  # Deploy to staging environment
  fly deploy --config fly.staging.toml
  ```
  **Verify**: Staging deployment successful

- [ ] **Smoke Test Staging**
  ```bash
  # Basic health checks
  curl https://prismatic-staging.fly.dev/api/health
  curl https://prismatic-staging.fly.dev/api/version
  ```
  **Expected**: Health check passes, version updated

- [ ] **Run Staging Test Suite**
  - Critical user journeys tested
  - Authentication flow tested
  - Data integrity verified

- [ ] **Deploy to Production**
  ```bash
  # Deploy to production
  fly deploy --config fly.production.toml

  # Or manual release process:
  git checkout main
  git pull origin main
  mix release
  _build/prod/rel/prismatic/bin/prismatic daemon
  ```

- [ ] **Run Database Migrations** (if applicable)
  ```bash
  # Production migration
  fly ssh console --app prismatic-production
  /app/bin/prismatic eval "Prismatic.Release.migrate"
  ```
  **Verify**: Migrations applied successfully

### Post-Deployment Verification

- [ ] **Health Checks Pass**
  ```bash
  # Production health endpoint
  curl https://prismatic.fly.dev/api/health
  # Expected: {"status": "healthy", ...}
  ```

- [ ] **Smoke Tests Pass**
  - [ ] Homepage loads
  - [ ] User can login
  - [ ] Critical API endpoints respond
  - [ ] Database queries work

- [ ] **Application Logs Clean**
  ```bash
  # Check for errors in logs
  fly logs --app prismatic-production | grep -i error
  ```
  **Expected**: No new critical errors

- [ ] **Metrics Look Normal**
  - [ ] Request rate similar to baseline
  - [ ] Latency within acceptable range (P95 < 500ms)
  - [ ] Error rate < 1%
  - [ ] Memory usage stable

### Monitoring Setup

- [ ] **Grafana Dashboard Monitoring**
  - Open production dashboard
  - Watch metrics for 30 minutes
  - Alert on anomalies

- [ ] **Error Tracking Active**
  - Sentry/error tracker reviewed
  - New errors investigated
  - Error rate acceptable

- [ ] **Alerts Configured**
  - PagerDuty/alert system active
  - On-call engineer confirmed
  - Escalation path clear

---

## Post-Release Checklist

**Timeline**: 24-48 hours after release

**Goal**: Confirm stability and document learnings

### Monitoring (First 24 Hours)

- [ ] **Metrics Stable** (check at +1h, +6h, +24h)
  - [ ] Request rate normal
  - [ ] Latency acceptable
  - [ ] Error rate < baseline
  - [ ] Memory usage stable

- [ ] **No Critical Alerts**
  - [ ] PagerDuty quiet
  - [ ] Error tracking clean
  - [ ] User reports minimal

- [ ] **Database Performance Acceptable**
  - [ ] Query times normal
  - [ ] Connection pool healthy
  - [ ] No slow queries

- [ ] **Customer Feedback Positive**
  - [ ] Support tickets normal volume
  - [ ] No widespread issues reported
  - [ ] Feature feedback collected

### Documentation (First 48 Hours)

- [ ] **Tag Production Release**
  ```bash
  # Tag successful release
  git tag -a v$(cat VERSION) -m "Production release $(date +%Y-%m-%d)"
  git push origin v$(cat VERSION)
  ```

- [ ] **Update Deployment Log**
  ```markdown
  ## Deployment Log

  **Date**: 2025-10-19
  **Version**: v1.2.3
  **Deployed By**: <engineer_name>
  **Duration**: <deployment_time>
  **Downtime**: <if_any>

  ### Changes
  - Feature A
  - Bug fix B
  - Migration C

  ### Issues Encountered
  - None / <list_issues>

  ### Metrics
  - Error rate: 0.1% (baseline: 0.15%)
  - P95 latency: 280ms (baseline: 300ms)
  - Uptime: 100%
  ```
  **Save in**: `deployment-logs/YYYY-MM-DD-vX.Y.Z.md`

- [ ] **Close GitHub Milestone**
  - Mark milestone as complete
  - Move incomplete issues to next milestone
  - Archive release branch

- [ ] **Announce Release**
  - Post release notes (blog, changelog)
  - Notify users of new features
  - Thank contributors

### Retrospective (Within 1 Week)

- [ ] **Hold Release Retrospective**
  - What went well?
  - What could be improved?
  - Any near-misses or issues?

- [ ] **Update Runbooks**
  - Incorporate lessons learned
  - Update deployment checklist
  - Improve monitoring

- [ ] **Technical Debt Assessment**
  - Identify new tech debt introduced
  - Plan cleanup tasks
  - Schedule refactoring

---

## Hotfix Fast Path

**Use when**: Critical production bug requires immediate fix

**Timeline**: 1-2 hours (bypass standard release process)

### Hotfix Preparation (15 min)

- [ ] **Verify Severity**
  - [ ] Production outage OR
  - [ ] Data loss/corruption OR
  - [ ] Security vulnerability OR
  - [ ] Critical feature broken

  **If not critical**: Use standard release process instead

- [ ] **Create Hotfix Branch**
  ```bash
  # Branch from production tag
  git checkout v1.2.3  # Current production version
  git checkout -b hotfix/critical-bug-fix
  ```

- [ ] **Notify Team**
  - Post in Slack: "HOTFIX IN PROGRESS: <issue>"
  - Tag on-call engineer
  - Pause other deployments

### Hotfix Development (30 min)

- [ ] **Write Minimal Fix**
  - Only fix critical issue
  - No refactoring
  - No feature additions

- [ ] **Write Test**
  ```bash
  # Add regression test for bug
  vim test/hotfix_critical_bug_test.exs
  ```

- [ ] **Quick Quality Check** (REDUCED - not full checklist)
  ```bash
  # Compile without warnings
  mix compile --warnings-as-errors

  # Run affected tests only
  mix test test/hotfix_critical_bug_test.exs
  mix test test/integration/critical_path_test.exs

  # Skip: full test suite, credo, hygiene scan (do post-hotfix)
  ```

- [ ] **Bypass Pre-Commit Hook** (if needed)
  ```bash
  # Emergency commit
  git commit -m "hotfix: critical bug fix [skip ci]" --no-verify
  ```

### Hotfix Deployment (15 min)

- [ ] **Quick Code Review**
  - Pair with one other engineer
  - Focus on correctness, not style
  - Approve for emergency deploy

- [ ] **Deploy to Staging**
  ```bash
  fly deploy --config fly.staging.toml
  ```
  **Verify**: Bug fixed in staging

- [ ] **Deploy to Production**
  ```bash
  # Skip CI with [skip ci] tag
  git push origin hotfix/critical-bug-fix

  # Deploy directly
  fly deploy --config fly.production.toml
  ```

- [ ] **Verify Fix**
  ```bash
  # Test production endpoint
  curl https://prismatic.fly.dev/api/health

  # Verify bug no longer reproduces
  <manual_test_steps>
  ```

### Post-Hotfix (30 min - do immediately after)

- [ ] **Tag Hotfix Release**
  ```bash
  git tag -a v1.2.4-hotfix -m "Hotfix: critical bug fix"
  git push origin v1.2.4-hotfix
  ```

- [ ] **Merge to Main**
  ```bash
  git checkout main
  git merge hotfix/critical-bug-fix
  git push origin main
  ```

- [ ] **Run Full Quality Checks** (post-deployment)
  ```bash
  # Now run full checklist
  mix credo --strict
  mix hygiene.scan --strict
  mix test
  ```
  **If fails**: Create follow-up PR to fix

- [ ] **Create Incident Report**
  ```markdown
  ## Hotfix Incident Report

  **Date**: 2025-10-19 14:30 UTC
  **Hotfix Version**: v1.2.4-hotfix
  **Issue**: <description>
  **Root Cause**: <what caused it>
  **Fix**: <what was changed>
  **Downtime**: <if any>

  ### Timeline
  - 14:00 - Issue detected
  - 14:15 - Hotfix development started
  - 14:30 - Deployed to production
  - 14:35 - Verified fix

  ### Prevention
  - [ ] Add test for regression
  - [ ] Update monitoring alerts
  - [ ] Improve pre-release testing

  ### Follow-up Tasks
  - [ ] Full quality check (created PR #XXX)
  - [ ] Postmortem meeting scheduled
  ```
  **Save in**: `incident-reports/YYYY-MM-DD-hotfix-vX.Y.Z.md`

- [ ] **Update Monitoring**
  - Add alert for this issue (if applicable)
  - Update dashboard with new metric
  - Document detection method

---

## Rollback Procedure

**Use when**: Deployment causes production issues

**Timeline**: 5-15 minutes

### Quick Rollback (5 min)

- [ ] **Identify Last Good Version**
  ```bash
  # List recent tags
  git tag -l --sort=-creatordate | head -5

  # Example output:
  # v1.2.3-hotfix  (current - broken)
  # v1.2.3         (last good)
  # v1.2.2
  ```

- [ ] **Rollback on Fly.io**
  ```bash
  # List recent releases
  fly releases --app prismatic-production

  # Rollback to previous release
  fly releases rollback --app prismatic-production
  ```

- [ ] **Verify Rollback**
  ```bash
  # Check version endpoint
  curl https://prismatic.fly.dev/api/version
  # Expected: Previous version number

  # Check health
  curl https://prismatic.fly.dev/api/health
  # Expected: Healthy status
  ```

### Database Rollback (if migrations run)

- [ ] **Rollback Migrations**
  ```bash
  fly ssh console --app prismatic-production

  # Inside production shell:
  /app/bin/prismatic eval "Prismatic.Release.rollback(1)"
  # Or: mix ecto.rollback --step 1
  ```

- [ ] **Restore Database Backup** (if migration not reversible)
  ```bash
  # CRITICAL: Only if migration rollback failed
  fly postgres restore <backup_id> --app prismatic-postgres
  ```
  **⚠️ WARNING**: This will lose data created after backup

### Communication

- [ ] **Notify Stakeholders**
  ```
  Subject: Production Rollback Completed

  We have rolled back to version v1.2.3 due to issues with v1.2.4.

  Status: Production is stable at previous version
  Impact: <describe any data loss or downtime>
  Next Steps: Root cause analysis and fix development

  Timeline:
  - 15:00 - Issues detected
  - 15:05 - Rollback initiated
  - 15:10 - Rollback complete, system stable
  ```

- [ ] **Create Incident Report**
  - Document what went wrong
  - Why rollback was necessary
  - Lessons learned
  - Prevention plan

---

## Release Templates

### Release Branch Template

```bash
# Create release branch
git checkout -b release/v1.2.3 main

# Update version
echo "1.2.3" > VERSION

# Update changelog
vim CHANGELOG.md
# Add:
## [1.2.3] - 2025-10-19
### Added
- Feature A
### Fixed
- Bug B
### Changed
- Improvement C

# Commit version bump
git add VERSION CHANGELOG.md
git commit -m "chore: bump version to 1.2.3"

# Create PR
gh pr create --title "Release v1.2.3" --body "$(cat CHANGELOG.md)"
```

### Deployment Announcement Template

```markdown
## Production Deployment - v1.2.3

**Scheduled**: 2025-10-19 15:00 UTC
**Expected Duration**: 15 minutes
**Downtime**: None (rolling deployment)

### Changes

**New Features**
- Feature A: <description>
- Feature B: <description>

**Bug Fixes**
- Fixed issue with X
- Resolved problem with Y

**Improvements**
- Performance optimization in Z
- Updated dependency W

### Rollback Plan

If issues occur:
1. Fly.io rollback: `fly releases rollback`
2. Database rollback: `Prismatic.Release.rollback(1)`
3. Notify team in #incidents

### Monitoring

Watch for 30 minutes post-deployment:
- Grafana: https://grafana.example.com/d/production
- Sentry: https://sentry.io/prismatic/production
- Logs: `fly logs --app prismatic-production`

### Support

On-call: @engineer_name
Backup: @engineer_name_2
```

---

## Checklist Summary

### Standard Release (2-3 days)

```
Pre-Release (Day -2):
✅ Code quality checks
✅ Test suite passes
✅ Dependencies updated
✅ Documentation current

Deployment (Day 0):
✅ Backup database
✅ Deploy staging → test → deploy production
✅ Smoke tests pass

Post-Release (Day +1):
✅ Metrics stable
✅ Tag release
✅ Document learnings
```

### Hotfix Release (1-2 hours)

```
Hotfix Preparation (15 min):
✅ Verify severity
✅ Create hotfix branch
✅ Notify team

Hotfix Development (30 min):
✅ Minimal fix only
✅ Quick test
✅ Bypass full quality gates

Hotfix Deployment (15 min):
✅ Deploy staging → production
✅ Verify fix
✅ Merge to main

Post-Hotfix (30 min):
✅ Full quality checks
✅ Incident report
✅ Update monitoring
```

---

## Appendix

### Useful Commands

```bash
# Version management
cat VERSION
echo "1.2.4" > VERSION

# Deployment
fly deploy --config fly.production.toml
fly releases --app prismatic-production
fly releases rollback --app prismatic-production

# Database
fly postgres backup create --app prismatic-postgres
fly postgres restore <backup_id> --app prismatic-postgres

# Monitoring
fly logs --app prismatic-production
fly status --app prismatic-production
curl https://prismatic.fly.dev/api/health

# Git
git tag -a v1.2.3 -m "Release 1.2.3"
git push origin v1.2.3
git log --oneline --decorate
```

### Emergency Contacts

**Platform Team**:
- On-call rotation: <pagerduty_link>
- Slack channel: #incidents
- Escalation: <manager_contact>

**Infrastructure**:
- Fly.io support: support@fly.io
- Database admin: <db_admin_contact>

---

## Maintenance

**Review Schedule**: After each major release

**Update Triggers**:
- New deployment platform
- Process improvements discovered
- Incident postmortem recommendations

**Last Reviewed**: 2025-10-19
**Next Review**: After next major release

---

**END OF RELEASE CHECKLIST**

_For improvements to this checklist, create PR with label `process-improvement`._
