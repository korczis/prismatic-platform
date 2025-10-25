# ROLLBACK.md - Emergency Rollback Procedures

**Purpose**: Quickly revert recent hygiene enforcement changes in case of production issues or false positives blocking legitimate development.

**Last Updated**: 2025-10-19
**Maintained By**: Rollback Librarian

---

## Quick Navigation

- [Emergency Rollback (5 min)](#emergency-rollback-5-min)
- [Scenario 1: Disable CI Quality Gates](#scenario-1-disable-ci-quality-gates)
- [Scenario 2: Disable Pre-Commit Hook](#scenario-2-disable-pre-commit-hook)
- [Scenario 3: Revert Hygiene PRs](#scenario-3-revert-hygiene-prs)
- [Scenario 4: Rollback Mix Tasks](#scenario-4-rollback-mix-tasks)
- [Verification Steps](#verification-steps)
- [Restoration Checklist](#restoration-checklist)

---

## Emergency Rollback (5 min)

**CRITICAL: Use this when quality gates are blocking urgent production hotfix**

### Step 1: Disable Pre-Commit Hook (30 seconds)

```bash
# Move pre-commit hook out of the way
cd /Users/korczis/dev/prismatic-platform
mv .git/hooks/pre-commit .git/hooks/pre-commit.disabled

# Verify hook disabled
ls -la .git/hooks/pre-commit
# Should return: No such file or directory
```

**Why**: Allows local commits without hygiene checks.

**Restore**: `mv .git/hooks/pre-commit.disabled .git/hooks/pre-commit`

### Step 2: Disable CI Quality Gates (1 minute)

**Option A: Temporary Skip (Fastest)**

```bash
# Add skip marker to commit message
git commit -m "hotfix: critical production issue [skip ci]"
git push origin main
```

**Option B: Disable Workflow (More Control)**

```bash
# Edit workflow file
vim .github/workflows/quality-gates.yml

# Change line 3-4 from:
#   push:
#     branches: [ main, develop ]
# To:
#   push:
#     branches: [ __DISABLED__ ]

# Commit and push
git add .github/workflows/quality-gates.yml
git commit -m "temp: disable quality gates for hotfix"
git push origin main
```

**Restore**: Revert commit or change branches back to `[ main, develop ]`

### Step 3: Push Hotfix

```bash
# Now you can push without hygiene blocks
git add .
git commit -m "hotfix: critical issue [skip ci]"
git push origin main
```

### Step 4: Re-enable After Hotfix

```bash
# Restore pre-commit hook
mv .git/hooks/pre-commit.disabled .git/hooks/pre-commit

# Restore CI workflow (if changed)
git revert HEAD~1  # Reverts "temp: disable quality gates"
git push origin main
```

**Total Time**: 5 minutes

---

## Scenario 1: Disable CI Quality Gates

**When**: Quality gates causing false positives in CI pipeline

**Impact**: Allows merging PRs without hygiene checks (TEMPORARY ONLY)

### Complete Workflow Disable

```bash
cd /Users/korczis/dev/prismatic-platform

# Rename workflow to disable
mv .github/workflows/quality-gates.yml \
   .github/workflows/quality-gates.yml.disabled

# Commit change
git add .github/workflows/
git commit -m "temp: disable quality gates workflow"
git push origin main

# Verify: Check GitHub Actions tab - quality-gates workflow should not run
```

**Restore**:
```bash
mv .github/workflows/quality-gates.yml.disabled \
   .github/workflows/quality-gates.yml
git add .github/workflows/quality-gates.yml
git commit -m "restore: re-enable quality gates workflow"
git push origin main
```

### Selective Gate Disable

**Disable only specific checks** (e.g., String.to_atom check causing false positives):

```bash
# Edit workflow
vim .github/workflows/quality-gates.yml

# Comment out problematic step (lines 60-75):
    # - name: STATIC ANALYSIS - Memory Safety (String.to_atom)
    #   run: |
    #     echo "🔍 STATIC ANALYSIS: Memory safety violations"
    #     VIOLATIONS=$(grep -rn "String\.to_atom(" lib/ apps/*/lib/ ...)
    #     ...

# Commit
git add .github/workflows/quality-gates.yml
git commit -m "temp: disable String.to_atom check"
git push origin main
```

**Restore**:
```bash
# Uncomment the step
git revert HEAD
git push origin main
```

---

## Scenario 2: Disable Pre-Commit Hook

**When**: Pre-commit hook blocking local development

**Impact**: Developers can commit without hygiene checks (local only)

### Individual Developer Disable

```bash
# Each developer runs locally:
cd /Users/korczis/dev/prismatic-platform

# Option 1: Rename hook
mv .git/hooks/pre-commit .git/hooks/pre-commit.disabled

# Option 2: Make hook non-executable
chmod -x .git/hooks/pre-commit

# Verify
git commit -m "test"
# Should succeed without hygiene checks
```

**Restore**:
```bash
# Option 1:
mv .git/hooks/pre-commit.disabled .git/hooks/pre-commit

# Option 2:
chmod +x .git/hooks/pre-commit
```

### Team-Wide Disable

```bash
# Remove hook from repository
cd /Users/korczis/dev/prismatic-platform
rm .githooks/pre-commit

# Or modify setup script to skip hook installation
vim scripts/setup-quality-gates.sh
# Comment out: cp .githooks/pre-commit .git/hooks/pre-commit

# Commit
git add .githooks/ scripts/
git commit -m "temp: disable pre-commit hook installation"
git push origin main

# Team members run:
git pull
rm .git/hooks/pre-commit  # Remove existing hook
```

**Restore**:
```bash
# Restore hook file
git revert HEAD  # Reverts removal commit
git push origin main

# Team members reinstall:
git pull
./scripts/setup-quality-gates.sh
```

---

## Scenario 3: Revert Hygiene PRs

**When**: Need to completely rollback hygiene enforcement implementation

**Impact**: Returns to pre-hygiene state (NO quality gates)

### Identify Hygiene Commits

```bash
cd /Users/korczis/dev/prismatic-platform

# Find hygiene-related commits
git log --oneline --grep="hygiene\|guard\|sleep\|atom\|quality" -20

# Example output:
# bf6614b Enhance CI/CD pipeline metrics collection
# a998d3f Add utility scripts and Archer Supreme framework
# (find commit hashes for hygiene PRs)
```

### Revert Strategy A: Individual Commit Revert

**Revert specific commits** (safest - preserves other changes):

```bash
# Revert each hygiene commit (newest first)
git revert bf6614b  # CI/CD metrics
git revert <hygiene_commit_2>
git revert <hygiene_commit_3>

# Resolve conflicts if any
git status
git add .
git revert --continue

# Push reverts
git push origin main
```

### Revert Strategy B: Hard Reset (DANGEROUS)

**Reset to commit before hygiene implementation** (LOSES all changes after that point):

```bash
# BACKUP FIRST
git checkout -b backup-before-rollback
git push origin backup-before-rollback

# Find commit before hygiene (e.g., Oct 18)
git log --oneline --since="2025-10-18" --until="2025-10-19"
# Identify last good commit: e.g., abc1234

# Hard reset (POINT OF NO RETURN)
git checkout main
git reset --hard abc1234

# Force push (DANGEROUS - coordinate with team)
git push --force origin main
```

**⚠️ WARNING**: Hard reset + force push will:
- Delete all commits after reset point
- Break all branches based on deleted commits
- Require team to abandon local changes and re-clone

**Use only if**: Hygiene implementation completely broken and no other option.

### Revert Strategy C: Cherry-Pick Good Commits

**Keep good changes, exclude hygiene** (most surgical):

```bash
# Create new branch from good base
git checkout -b rollback-hygiene abc1234  # commit before hygiene

# Cherry-pick non-hygiene commits
git log abc1234..main --oneline  # List all commits
git cherry-pick <commit_hash_1>  # Pick good commits
git cherry-pick <commit_hash_2>
# (skip hygiene commits)

# Replace main
git checkout main
git reset --hard rollback-hygiene
git push --force origin main  # Requires coordination
```

---

## Scenario 4: Rollback Mix Tasks

**When**: `mix hygiene.scan` task causing issues

**Impact**: Removes hygiene scanning capability

### Remove Mix Task

```bash
cd /Users/korczis/dev/prismatic-platform

# Delete hygiene scan task
rm apps/prismatic/lib/mix/tasks/hygiene.scan.ex

# Remove whitelist config (if exists)
rm config/hygiene_whitelist.exs

# Commit
git add apps/prismatic/lib/mix/tasks/
git add config/
git commit -m "rollback: remove hygiene.scan mix task"
git push origin main

# Verify removal
mix help | grep hygiene
# Should return nothing
```

**Restore**:
```bash
git revert HEAD
git push origin main
```

### Disable Without Removal

```bash
# Modify task to no-op
vim apps/prismatic/lib/mix/tasks/hygiene.scan.ex

# Change run/1 to:
def run(_args) do
  Mix.shell().info("Hygiene scan temporarily disabled")
  :ok
end

# Commit
git add apps/prismatic/lib/mix/tasks/hygiene.scan.ex
git commit -m "temp: disable hygiene scan task"
git push origin main
```

**Restore**:
```bash
git revert HEAD
git push origin main
```

---

## Verification Steps

**After each rollback scenario, verify**:

### 1. Local Commit Works

```bash
# Make trivial change
echo "# test" >> README.md

# Commit without errors
git add README.md
git commit -m "test: verify commit works"

# Clean up
git reset --soft HEAD~1
git checkout README.md
```

**Expected**: Commit succeeds without hygiene errors

### 2. CI Pipeline Works

```bash
# Push test commit
git checkout -b test-rollback
echo "# test" >> README.md
git add README.md
git commit -m "test: verify CI works"
git push origin test-rollback

# Check GitHub Actions: https://github.com/YOUR_ORG/prismatic-platform/actions
# Expected: Pipeline runs without quality-gates failures

# Clean up
git checkout main
git branch -D test-rollback
git push origin --delete test-rollback
```

### 3. Mix Tasks Available

```bash
# List mix tasks
mix help

# Expected (if hygiene NOT removed):
# mix hygiene.scan          # Scan for code hygiene violations

# Expected (if hygiene removed):
# (no hygiene task listed)
```

### 4. Build Succeeds

```bash
# Clean build
mix clean
mix deps.get
mix compile

# Expected: No errors, no warnings
```

### 5. Tests Pass

```bash
# Run test suite
mix test

# Expected: All tests pass (may have some skipped)
```

---

## Restoration Checklist

**When ready to re-enable hygiene enforcement**:

### Pre-Restoration

- [ ] Verify rollback reason resolved (false positives fixed, bugs patched)
- [ ] Update whitelist if needed (config/hygiene_whitelist.exs)
- [ ] Test hygiene checks on sample code
- [ ] Communicate restoration plan to team

### Restoration Steps

1. **Restore Pre-Commit Hook**
   ```bash
   cp .githooks/pre-commit .git/hooks/pre-commit
   chmod +x .git/hooks/pre-commit
   ```

2. **Restore CI Workflow**
   ```bash
   # If renamed:
   mv .github/workflows/quality-gates.yml.disabled \
      .github/workflows/quality-gates.yml

   # If commented steps:
   git revert <commit_that_disabled_steps>

   # Commit and push
   git add .github/workflows/
   git commit -m "restore: re-enable quality gates"
   git push origin main
   ```

3. **Restore Mix Tasks** (if removed)
   ```bash
   git revert <commit_that_removed_tasks>
   git push origin main
   ```

4. **Team Sync**
   ```bash
   # Notify team to:
   git pull
   ./scripts/setup-quality-gates.sh  # Reinstall hooks
   ```

### Post-Restoration Verification

- [ ] Local commit blocked by pre-commit hook (expected)
- [ ] CI quality-gates job runs (check GitHub Actions)
- [ ] `mix hygiene.scan` works
- [ ] `mix hygiene.scan --strict` enforces rules
- [ ] Team confirmed hooks working

---

## Rollback Decision Matrix

| Scenario | Emergency | Team Impact | Data Loss Risk | Restore Complexity |
|----------|-----------|-------------|----------------|-------------------|
| Disable pre-commit hook | ✅ Fast (30s) | Low (local only) | None | Easy |
| Skip CI with [skip ci] | ✅ Fast (1m) | Low (single commit) | None | Easy |
| Disable CI workflow | Medium (5m) | Medium (all PRs) | None | Easy |
| Revert specific commits | Slow (30m) | Medium (conflicts) | Low | Medium |
| Hard reset + force push | ⚠️ Fast (10m) | ⚠️ HIGH (breaks branches) | ⚠️ HIGH | ⚠️ Hard |
| Remove mix tasks | Medium (15m) | Low (feature removal) | None | Easy |

**Recommendation Order**:
1. Try [skip ci] tag (fastest, safest)
2. Disable pre-commit hook (local only)
3. Disable CI workflow (temporary)
4. Revert specific commits (surgical)
5. Hard reset (LAST RESORT ONLY)

---

## Contact & Escalation

**If rollback doesn't work or causes new issues**:

1. **Check logs**:
   ```bash
   # Git operation logs
   cat .git/logs/HEAD

   # CI logs
   # GitHub Actions → quality-gates workflow → View logs
   ```

2. **Create backup before further changes**:
   ```bash
   git checkout -b emergency-backup-$(date +%Y%m%d-%H%M%S)
   git push origin emergency-backup-$(date +%Y%m%d-%H%M%S)
   ```

3. **Escalate**:
   - Create GitHub issue: "URGENT: Rollback assistance needed"
   - Tag: `@static-gatekeeper` `@observability-architect`
   - Include: Scenario attempted, error messages, git log output

4. **Nuclear option** (if platform completely broken):
   ```bash
   # Clone fresh from last known good state
   cd ~
   mv prismatic-platform prismatic-platform.broken
   git clone <repo_url> prismatic-platform
   cd prismatic-platform
   git checkout <last_good_commit_hash>
   ```

---

## Rollback Log Template

**Track rollback operations for audit trail**:

```markdown
## Rollback Event Log

**Date**: 2025-10-19
**Operator**: <your_name>
**Reason**: <why rollback needed>
**Scenario**: <which scenario used>

### Actions Taken

1. [ ] Disabled pre-commit hook
2. [ ] Disabled CI workflow
3. [ ] Reverted commits: <list commit hashes>
4. [ ] Removed mix tasks
5. [ ] Other: <describe>

### Verification Results

- Local commit: ✅ / ❌
- CI pipeline: ✅ / ❌
- Build: ✅ / ❌
- Tests: ✅ / ❌

### Issues Encountered

<describe any problems during rollback>

### Restoration Plan

<when/how hygiene will be re-enabled>

### Lessons Learned

<what to do differently next time>
```

**Save logs in**: `rollback-logs/YYYY-MM-DD-rollback-event.md`

---

## Maintenance Notes

**This document should be updated when**:
- New quality gates added
- Rollback scenarios discovered
- Team provides feedback on rollback process
- Git workflows change

**Review Schedule**: Quarterly or after each major hygiene enforcement change

**Last Reviewed**: 2025-10-19
**Next Review Due**: 2026-01-19

---

**END OF ROLLBACK PROCEDURES**

_For questions or improvements to this document, contact the Rollback Librarian via GitHub issue._
