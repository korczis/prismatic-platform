# Rollback Procedures - Hygiene Initiative

**Authority**: Rollback Librarian
**Last Updated**: 2025-10-19
**Version**: 1.0

## Overview

This document provides comprehensive rollback procedures for the Prismatic Platform hygiene improvement initiative. All procedures are designed to be executable by team members unfamiliar with the initiative under time-critical scenarios.

## Table of Contents

1. [Emergency Contact Information](#emergency-contact-information)
2. [Rollback Decision Matrix](#rollback-decision-matrix)
3. [Quick Rollback Commands](#quick-rollback-commands)
4. [Detailed Rollback Procedures](#detailed-rollback-procedures)
5. [Verification Steps](#verification-steps)
6. [Post-Rollback Actions](#post-rollback-actions)

---

## Emergency Contact Information

**Hygiene Initiative Team**:
- Architecture Lead: [Contact via PagerDuty]
- Platform Lead: [Contact via Slack #platform-alerts]
- On-Call Engineer: [PagerDuty rotation]

**Escalation Path**:
1. On-Call Engineer (Immediate)
2. Platform Lead (< 15 minutes)
3. Architecture Lead (< 30 minutes)
4. CTO (Critical incidents only)

---

## Rollback Decision Matrix

### When to Rollback

**IMMEDIATE ROLLBACK REQUIRED**:
- Production build failures (cannot deploy)
- CI/CD pipeline completely blocked
- Pre-commit hooks preventing ALL commits
- Critical hotfix blocked by quality gates

**ROLLBACK RECOMMENDED**:
- Quality gates causing > 2 hour delays
- Team productivity significantly impacted
- Excessive false positives in static analysis
- Emergency situation requiring rapid iteration

**NO ROLLBACK NEEDED**:
- Individual developer setup issues (fix locally)
- Single PR blocked (fix violations instead)
- Minor CI delays (< 10 minutes)
- Learning curve friction

### Rollback Scope Options

| Scope | What Gets Rolled Back | When to Use |
|-------|----------------------|-------------|
| **Full** | All hygiene changes + infrastructure | Production emergency |
| **Infrastructure** | Quality gates only (keep code fixes) | CI/CD issues only |
| **Partial** | Specific components (e.g., pre-commit hooks) | Targeted issues |
| **Code-Only** | Revert code changes (keep gates disabled) | Code regressions |

---

## Quick Rollback Commands

### Emergency: Full Rollback (< 5 minutes)

```bash
# 1. Disable quality gates immediately (30 seconds)
git checkout main
mv .githooks/pre-commit .githooks/pre-commit.disabled
git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.disabled
git commit -m "EMERGENCY: Disable quality gates [ROLLBACK]" --no-verify
git push --no-verify

# 2. Revert last 3 hygiene PRs (2 minutes)
git revert --no-commit HEAD~3..HEAD
git commit -m "EMERGENCY: Revert hygiene PRs [ROLLBACK]" --no-verify
git push --no-verify

# 3. Notify team (1 minute)
./scripts/notify-team-rollback.sh "Emergency rollback completed. Quality gates disabled."

# Total time: ~5 minutes
```

### Partial: Disable Quality Gates Only (< 1 minute)

```bash
# Keep code improvements, disable enforcement only
mv .githooks/pre-commit .githooks/pre-commit.disabled
git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.disabled
git commit -m "TEMP: Disable quality gates for emergency" --no-verify
git push --no-verify
```

### Local: Disable Pre-Commit Hook (< 10 seconds)

```bash
# Individual developer bypass (local only)
chmod -x .git/hooks/pre-commit
# or
rm .git/hooks/pre-commit
```

---

## Detailed Rollback Procedures

### Procedure 1: Full Hygiene Initiative Rollback

**Scenario**: Complete rollback of all hygiene changes
**Time Required**: 10-15 minutes
**Risk Level**: Low (restores known-good state)

#### Step 1: Disable Quality Gates Infrastructure (2 minutes)

```bash
cd /path/to/prismatic-platform

# Verify you're on main branch
git checkout main
git pull origin main

# Disable pre-commit hooks
if [ -f .githooks/pre-commit ]; then
  mv .githooks/pre-commit .githooks/pre-commit.disabled
  echo "✅ Pre-commit hook disabled"
else
  echo "⚠️  Pre-commit hook not found (already disabled?)"
fi

# Disable CI quality gates
if [ -f .github/workflows/quality-gates.yml ]; then
  git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.disabled
  echo "✅ CI quality gates disabled"
else
  echo "⚠️  Quality gates workflow not found (already disabled?)"
fi

# Commit infrastructure changes
git add .
git commit -m "ROLLBACK: Disable quality gates infrastructure [EMERGENCY]" --no-verify
git push origin main --no-verify
```

#### Step 2: Identify Hygiene PRs to Revert (2 minutes)

```bash
# Find hygiene-related commits
git log --oneline --grep="hygiene\|Decimal\|Process.sleep\|String.to_atom\|Quality Gates" -20

# Expected commits (verify these match your repository):
# - PR-4: Quality Gates Infrastructure
# - PR-3: String.to_atom Pilot (32 violations)
# - PR-2: Process.sleep→Scheduler Migration (45 violations)
# - PR-1: Decimal Guard Detox (4 violations)

# Note the commit SHAs for next step
```

#### Step 3: Revert Hygiene PRs (5 minutes)

```bash
# Option A: Revert last N commits (if hygiene PRs are most recent)
git revert --no-commit HEAD~4..HEAD
git commit -m "ROLLBACK: Revert hygiene PRs (PR-1, PR-2, PR-3, PR-4)" --no-verify

# Option B: Revert specific commits by SHA (if hygiene PRs are not consecutive)
COMMIT_PR4="abc123"  # Replace with actual SHA
COMMIT_PR3="def456"
COMMIT_PR2="ghi789"
COMMIT_PR1="jkl012"

git revert --no-commit $COMMIT_PR4 $COMMIT_PR3 $COMMIT_PR2 $COMMIT_PR1
git commit -m "ROLLBACK: Revert hygiene PRs (PR-1, PR-2, PR-3, PR-4)" --no-verify

# Push reverts
git push origin main --no-verify
```

#### Step 4: Remove Support Modules (3 minutes)

```bash
# Remove Support.Scheduler module
if [ -f apps/prismatic_core/lib/support/scheduler.ex ]; then
  git rm apps/prismatic_core/lib/support/scheduler.ex
  echo "✅ Support.Scheduler removed"
fi

# Remove Support.AtomValidator module
if [ -f apps/prismatic_core/lib/support/atom_validator.ex ]; then
  git rm apps/prismatic_core/lib/support/atom_validator.ex
  echo "✅ Support.AtomValidator removed"
fi

# Remove Support.Telemetry module (if added)
if [ -f apps/prismatic_core/lib/support/telemetry.ex ]; then
  git rm apps/prismatic_core/lib/support/telemetry.ex
  echo "✅ Support.Telemetry removed"
fi

# Commit removal
git commit -m "ROLLBACK: Remove hygiene support modules" --no-verify
git push origin main --no-verify
```

#### Step 5: Verify System Functionality (3 minutes)

```bash
# Clean and rebuild
mix deps.get
mix compile

# Verify compilation succeeds (warnings are OK after rollback)
if [ $? -eq 0 ]; then
  echo "✅ Compilation successful"
else
  echo "❌ Compilation failed - check errors"
  exit 1
fi

# Run test suite
mix test

if [ $? -eq 0 ]; then
  echo "✅ Tests passing"
else
  echo "⚠️  Some tests failing - review failures"
fi

# Start server to verify functionality
echo "Starting server for manual verification..."
mix phx.server &
SERVER_PID=$!
sleep 10

# Check server health
curl -f http://localhost:4000/api/health
if [ $? -eq 0 ]; then
  echo "✅ Server responding"
else
  echo "❌ Server not responding"
fi

# Stop server
kill $SERVER_PID
```

#### Step 6: Notify Team (1 minute)

```bash
# Post to Slack
./scripts/notify-team.sh "ROLLBACK COMPLETE: Hygiene initiative fully rolled back. All quality gates disabled. System verified functional."

# Or manually:
# - Post to #platform-alerts channel
# - Include: Reason for rollback, current state, next steps
# - Tag: @platform-team
```

**Expected Results**:
- ✅ Pre-commit hooks disabled (developers can commit without checks)
- ✅ CI quality gates disabled (builds pass without static analysis)
- ✅ Code reverted to pre-hygiene state
- ✅ Support modules removed
- ✅ System compiles and runs
- ✅ Team notified

---

### Procedure 2: Infrastructure-Only Rollback

**Scenario**: Keep code improvements, disable quality gate enforcement
**Time Required**: 3-5 minutes
**Risk Level**: Very Low

#### Step 1: Disable Pre-Commit Hooks (1 minute)

```bash
cd /path/to/prismatic-platform
git checkout main

# Rename to disable (preserves for future re-enable)
mv .githooks/pre-commit .githooks/pre-commit.disabled

# Commit change
git add .githooks/
git commit -m "ROLLBACK: Disable pre-commit hooks temporarily" --no-verify
git push origin main --no-verify
```

#### Step 2: Disable CI Quality Gates (2 minutes)

```bash
# Rename workflow file (disables in CI)
git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.disabled

# Commit change
git commit -m "ROLLBACK: Disable CI quality gates temporarily" --no-verify
git push origin main --no-verify
```

#### Step 3: Verify CI Pipeline (2 minutes)

```bash
# Trigger test build
git commit --allow-empty -m "Test build after quality gates disabled"
git push origin main

# Monitor CI pipeline
echo "Check CI at: https://github.com/org/prismatic-platform/actions"
echo "Verify that quality-gates job is skipped (workflow disabled)"
```

**Expected Results**:
- ✅ Code improvements remain in place
- ✅ Developers can commit without pre-commit checks
- ✅ CI builds succeed without quality gate job
- ✅ System functionality unchanged

---

### Procedure 3: Support Module Removal

**Scenario**: Remove Support.Scheduler and Support.AtomValidator modules
**Time Required**: 5-10 minutes
**Risk Level**: Medium (requires code changes)

#### Step 1: Identify Usages (3 minutes)

```bash
# Find all usages of Support.Scheduler
grep -rn "Support.Scheduler" apps/ lib/

# Find all usages of Support.AtomValidator
grep -rn "Support.AtomValidator" apps/ lib/

# Save output for reference
grep -rn "Support.Scheduler\|Support.AtomValidator" apps/ lib/ > /tmp/support_usages.txt

echo "Found usages saved to /tmp/support_usages.txt"
echo "Review this file to determine impact of removal"
```

#### Step 2: Revert Modules Using Support (5 minutes)

```bash
# Revert files that use Support.Scheduler
# (These are the files that were migrated from Process.sleep)

# Critical modules (from PR-2):
FILES_TO_REVERT=(
  "apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex"
  "apps/prismatic/lib/mix/tasks/blackboard/dev.ex"
  "apps/prismatic_crawler/lib/prismatic_crawler/czech_registry_crawler.ex"
)

for file in "${FILES_TO_REVERT[@]}"; do
  if [ -f "$file" ]; then
    # Find the commit before Support.Scheduler was introduced
    BEFORE_COMMIT=$(git log --oneline "$file" | grep -B1 "Scheduler" | tail -1 | cut -d' ' -f1)

    if [ -n "$BEFORE_COMMIT" ]; then
      git checkout "$BEFORE_COMMIT" -- "$file"
      echo "✅ Reverted $file"
    else
      echo "⚠️  Could not find pre-hygiene version of $file"
    fi
  fi
done

# Commit reverts
git commit -m "ROLLBACK: Revert modules using Support.Scheduler" --no-verify
```

#### Step 3: Remove Support Modules (1 minute)

```bash
# Remove the modules
git rm apps/prismatic_core/lib/support/scheduler.ex
git rm apps/prismatic_core/lib/support/atom_validator.ex
git rm apps/prismatic_core/lib/support/telemetry.ex

# Commit removal
git commit -m "ROLLBACK: Remove Support.* hygiene modules" --no-verify
git push origin main --no-verify
```

#### Step 4: Verify Compilation (1 minute)

```bash
mix deps.get
mix compile

# Should succeed (with potential warnings)
if [ $? -eq 0 ]; then
  echo "✅ Compilation successful after Support module removal"
else
  echo "❌ Compilation failed - manual intervention required"
  echo "Check error messages and fix remaining references"
fi
```

**Expected Results**:
- ✅ Support modules removed
- ✅ Files using Support modules reverted to pre-hygiene versions
- ✅ System compiles successfully
- ⚠️  Original violations return (Process.sleep, String.to_atom)

---

### Procedure 4: Partial Module Rollback

**Scenario**: Rollback specific hygiene improvements (e.g., only Process.sleep changes)
**Time Required**: 5-10 minutes
**Risk Level**: Medium

#### Example: Rollback Process.sleep Changes Only

```bash
# Step 1: Find PR-2 commit (Process.sleep→Scheduler migration)
PR2_COMMIT=$(git log --oneline --grep="Process.sleep.*Scheduler" | head -1 | cut -d' ' -f1)

echo "Found PR-2 commit: $PR2_COMMIT"

# Step 2: Revert only PR-2
git revert --no-commit $PR2_COMMIT

# Step 3: Remove Support.Scheduler (now unused)
git rm apps/prismatic_core/lib/support/scheduler.ex

# Step 4: Commit rollback
git commit -m "ROLLBACK: Revert Process.sleep→Scheduler migration (PR-2)" --no-verify
git push origin main --no-verify

# Step 5: Verify
mix compile
mix test
```

**Expected Results**:
- ✅ Process.sleep changes rolled back
- ✅ String.to_atom and Decimal changes remain
- ✅ Support.Scheduler removed
- ✅ Support.AtomValidator still available

---

## Verification Steps

### Post-Rollback Health Checks

Run these checks after ANY rollback procedure:

#### 1. Compilation Check (Required)

```bash
# Clean build
mix deps.clean --all
mix deps.get
MIX_ENV=dev mix compile
MIX_ENV=test mix compile
MIX_ENV=prod mix compile

# All environments should compile
# Warnings are acceptable post-rollback
```

#### 2. Test Suite (Required)

```bash
# Run full test suite
mix test

# Acceptable outcomes:
# - All tests pass: Ideal
# - Tests pass with warnings: OK
# - Hygiene-related tests fail: Expected (can be removed)
# - Functional tests fail: PROBLEM - investigate
```

#### 3. Server Start (Required)

```bash
# Start Phoenix server
mix phx.server

# Verify:
# - Server starts without crashes
# - Homepage loads
# - API health endpoint responds
# - No error logs in console
```

#### 4. CI Pipeline (Required)

```bash
# Push empty commit to trigger CI
git commit --allow-empty -m "CI verification post-rollback"
git push origin main

# Verify:
# - CI pipeline runs
# - Builds complete successfully
# - No quality gate failures (should be disabled)
```

#### 5. Critical Functionality (Recommended)

```bash
# Test critical user flows:
# - User authentication
# - OSINT investigation creation
# - Data storage operations
# - Agent execution

# Manual testing or automated smoke tests
```

### Rollback Success Criteria

Rollback is considered successful when:

- ✅ System compiles in all environments
- ✅ Tests pass (or only hygiene tests fail)
- ✅ Server starts and responds to requests
- ✅ CI pipeline completes without errors
- ✅ Critical functionality works
- ✅ Team can commit and deploy normally

---

## Post-Rollback Actions

### Immediate Actions (Within 1 Hour)

1. **Document Rollback Reason**:
   ```bash
   # Create incident report
   cat > docs/incidents/INCIDENT-$(date +%Y%m%d-%H%M).md <<EOF
   # Hygiene Initiative Rollback Incident

   **Date**: $(date)
   **Severity**: [Critical/High/Medium]
   **Rollback Scope**: [Full/Infrastructure/Partial]

   ## Reason for Rollback
   [Describe what went wrong]

   ## Actions Taken
   [List rollback procedures executed]

   ## Current State
   [Describe system state after rollback]

   ## Next Steps
   [What needs to happen to re-enable hygiene improvements]
   EOF
   ```

2. **Notify Stakeholders**:
   - Post in #platform-alerts
   - Email platform-team@company.com
   - Update status page if production affected

3. **Create Follow-Up Tickets**:
   - Investigate root cause
   - Plan fixes for issues that caused rollback
   - Schedule re-deployment of hygiene improvements

### Within 24 Hours

1. **Root Cause Analysis**:
   - Why did rollback become necessary?
   - What could have prevented it?
   - What tests would have caught the issue?

2. **Fix Planning**:
   - Identify specific issues to address
   - Create detailed fix plan
   - Estimate time to resolution

3. **Team Retrospective**:
   - What went well in rollback process?
   - What could be improved?
   - Update rollback procedures based on learnings

### Within 1 Week

1. **Implement Fixes**:
   - Address root causes
   - Add tests to prevent recurrence
   - Update documentation

2. **Gradual Re-Enablement**:
   - Re-enable in phases (not all at once)
   - Monitor closely after each phase
   - Be ready to rollback again if needed

3. **Update Procedures**:
   - Incorporate lessons learned
   - Improve rollback documentation
   - Add new verification steps if needed

---

## Rollback Checklist

Use this checklist during rollback execution:

```markdown
## Rollback Execution Checklist

### Pre-Rollback
- [ ] Rollback decision approved by [Name/Role]
- [ ] Team notified of pending rollback
- [ ] Rollback procedure selected: [Full/Infrastructure/Partial]
- [ ] Backup of current state created (git SHA: _______)

### During Rollback
- [ ] Pre-commit hooks disabled
- [ ] CI quality gates disabled
- [ ] Code changes reverted (if applicable)
- [ ] Support modules removed (if applicable)
- [ ] Changes committed and pushed

### Post-Rollback Verification
- [ ] Compilation successful (dev/test/prod)
- [ ] Test suite results: [Pass/Partial/Fail]
- [ ] Server starts successfully
- [ ] CI pipeline completes
- [ ] Critical functionality verified

### Post-Rollback Actions
- [ ] Team notified of rollback completion
- [ ] Incident report created
- [ ] Root cause analysis scheduled
- [ ] Follow-up tickets created
- [ ] Retrospective scheduled

### Sign-Off
- Executed by: __________________
- Verified by: __________________
- Date/Time: __________________
```

---

## Troubleshooting

### Issue: Compilation Fails After Rollback

**Symptoms**: `mix compile` fails with errors

**Solution**:
```bash
# Clean everything and rebuild
mix deps.clean --all
rm -rf _build/
mix deps.get
mix compile

# If still failing, check for:
# - Merge conflicts in reverted files
# - Missing dependencies
# - Incomplete reverts
```

### Issue: Tests Fail After Rollback

**Symptoms**: `mix test` fails with errors

**Solution**:
```bash
# Identify which tests are failing
mix test --failed

# Common causes:
# 1. Hygiene-related tests that should be removed
# 2. Tests that depend on Support modules
# 3. Tests that expect quality gates to be enabled

# Quick fix: Remove hygiene test files
rm -rf apps/*/test/hygiene/
rm -rf test/hygiene/
```

### Issue: CI Pipeline Still Failing

**Symptoms**: CI fails even after disabling quality-gates.yml

**Solution**:
```bash
# Verify workflow file is actually disabled
ls -la .github/workflows/quality-gates.*

# Should see: quality-gates.yml.disabled
# If not, rename again and push:
git mv .github/workflows/quality-gates.yml .github/workflows/quality-gates.yml.disabled
git commit -m "Fix: Ensure quality gates disabled" --no-verify
git push origin main --no-verify
```

### Issue: Developers Still See Pre-Commit Hook

**Symptoms**: Developers report pre-commit checks still running

**Solution**:
```bash
# Pre-commit hooks are local, must disable on each machine
# Send message to team:

"Team: Pre-commit hooks have been disabled centrally.
Each developer needs to run locally:
  cd /path/to/prismatic-platform
  chmod -x .git/hooks/pre-commit

Or simply delete:
  rm .git/hooks/pre-commit"
```

---

## Contact and Support

**Emergency Support**: [PagerDuty rotation]
**Slack Channel**: #platform-alerts
**Documentation**: This file + `docs/ADR/`

**For Questions**:
- Rollback procedures: Contact Rollback Librarian
- Architecture decisions: Contact Architecture Lead
- CI/CD issues: Contact DevOps team

---

**Document History**:
- 2025-10-19: Initial version (v1.0)
- Last Tested: [To be updated after first rollback]
- Next Review: [30 days after first production usage]

---

**IMPORTANT**: This document should be tested in a non-production environment before relying on it for production rollbacks. Schedule a rollback drill quarterly.
