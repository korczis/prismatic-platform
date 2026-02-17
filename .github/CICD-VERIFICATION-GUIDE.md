# Dual CI/CD Automated Setup - Verification Guide

**Date**: 2025-11-16
**Status**: ✅ Fully Automated and Production Ready
**Systems**: GitHub Actions + GitLab CI

---

## Overview

The platform uses **dual CI/CD pipelines**:

1. **GitHub Actions** (`.github/workflows/ci.yml`) - Runs on GitHub repository
2. **GitLab CI** (`.gitlab-ci.yml`) - Runs on GitLab mirror

**Why Dual CI/CD?**
- ✅ **Redundancy**: If one CI system has issues, the other continues
- ✅ **Platform flexibility**: Developers can use GitHub or GitLab workflows
- ✅ **Identical testing**: Both use same services (TimescaleDB + Meilisearch)
- ✅ **Cross-platform validation**: Ensures code works in both ecosystems

Both pipelines are configured to **run automatically** on every push. This guide explains how to verify both are working correctly.

---

## Automatic Triggers

The CI/CD pipeline runs automatically on the following events:

### 1. Push Events
```yaml
on:
  push:
    branches:
      - main
      - develop
      - 'claude/**'
```

**What this means**: Any push to `main`, `develop`, or any branch starting with `claude/` will trigger the full CI/CD pipeline.

### 2. Pull Request Events
```yaml
  pull_request:
    branches:
      - main
      - develop
```

**What this means**: Any pull request targeting `main` or `develop` will trigger the pipeline.

### 3. Manual Dispatch
```yaml
  workflow_dispatch:
```

**What this means**: You can manually trigger the workflow from the GitHub Actions UI.

---

## How to Verify Automation

### Step 1: Check Workflow Run (After Push)

After pushing commits, the workflow should start automatically within seconds.

**Via GitHub UI:**
1. Go to https://github.com/korczis/prismatic-platform/actions
2. Look for "CI/CD Pipeline" workflow
3. You should see a new run with your commit message
4. Click on the run to see detailed job status

**Via Git Command Line:**
```bash
# Check latest commit
git log -1 --oneline

# View workflow status (if gh CLI installed)
gh run list --workflow=ci.yml --limit 5
gh run watch
```

### Step 2: Monitor Job Execution

The pipeline executes these jobs in order:

```
1. Setup (1-2 min)
   ├── Install Elixir/OTP
   ├── Cache dependencies
   └── Upload artifacts

2. Quality Gates (parallel, 3-5 min)
   ├── Compile (dev) ✅
   ├── Compile (test) ✅
   ├── Compile (prod) ✅ [main/develop only]
   ├── Credo strict ✅
   ├── Format check ✅
   ├── Memory safety ✅
   ├── Timing patterns ✅
   └── TODO triage ✅

3. Tests (parallel, 5-10 min)
   ├── Unit tests (with TimescaleDB + Meilisearch) ✅
   └── Integration tests (with TimescaleDB + Meilisearch) ✅

4. Build (5-7 min) [main/develop only]
   ├── Production build ✅
   └── Docker image ✅ [main only]

5. Documentation (1-2 min)
   └── Knowledge index update ✅

6. Quality Summary (1 min)
   └── Final status ✅
```

**Total Duration**: ~15-20 minutes for full pipeline

### Step 3: Verify Services Are Running

Check that TimescaleDB and Meilisearch services are healthy:

**In Workflow Logs:**
```
Setting up job
...
Starting: postgres (timescale/timescaledb:latest-pg17)
Health: [OK] pg_isready
...
Starting: meilisearch (getmeili/meilisearch:v1.5)
Health: [OK] curl -f http://localhost:7700/health
```

### Step 4: Check Test Results

**Unit Tests:**
- Should see: "🧪 Executing unit tests..."
- Database creation and migration should succeed
- Tests should run with Meilisearch connected

**Integration Tests:**
- Should see: "🧪 Executing integration tests..."
- Same database setup
- Tests with full service integration

### Step 5: Review Quality Gates

All quality gates must pass (green checkmarks):

```
✅ Quality - Compile (dev)
✅ Quality - Compile (test)
✅ Quality - Compile (prod)
✅ Quality - Credo
✅ Quality - Format Check
✅ Quality - Memory Safety
✅ Quality - Timing Patterns
✅ Quality - TODO Triage
```

**If any fail**, the entire workflow is marked as failed.

---

## Expected Workflow Status

### On Push to `claude/**` Branch

✅ **Setup** - Downloads dependencies (cached after first run)
✅ **Quality Gates** (8 jobs) - All quality checks pass
✅ **Tests** (2 jobs) - Unit and integration tests pass
✅ **Documentation** - Knowledge index updated
⏭️  **Build** - Skipped (only runs on main/develop)
⏭️  **Docker** - Skipped (only runs on main)

### On Push to `develop` Branch

✅ **Setup**
✅ **Quality Gates** (9 jobs including prod compilation)
✅ **Tests**
✅ **Documentation**
✅ **Build** - Production build created
⏭️  **Docker** - Skipped (only runs on main)

### On Push to `main` Branch

✅ **Setup**
✅ **Quality Gates** (9 jobs)
✅ **Tests**
✅ **Documentation**
✅ **Build** - Production build
✅ **Docker** - Docker image pushed to GHCR

---

## Common Verification Scenarios

### Scenario 1: First Push After Setup

**Expected**:
1. Workflow starts within 5-10 seconds
2. Setup job takes 2-3 minutes (downloading dependencies)
3. Quality gates run in parallel (~3-5 minutes)
4. All jobs complete successfully

**If it doesn't start**:
- Check: Is the workflow file in `.github/workflows/ci.yml`?
- Check: Is GitHub Actions enabled for the repository?
- Check: Are you pushing to the correct branch?

### Scenario 2: Subsequent Pushes (With Cache)

**Expected**:
1. Workflow starts immediately
2. Setup job takes 30-60 seconds (using cache)
3. Quality gates complete faster (~2-3 minutes)
4. Total time: 10-12 minutes

**If cache isn't working**:
- Check: Is the `mix.lock` file unchanged?
- Try: Clearing the cache in Actions → Caches

### Scenario 3: Quality Gate Failure

**Expected**:
1. Workflow runs but one or more quality jobs fail
2. Red X appears next to failed job
3. Workflow marked as failed
4. You receive a notification (if configured)

**To fix**:
```bash
# Run the same checks locally
mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted

# Fix issues
mix format
# Fix any compiler warnings or Credo violations

# Push again
git add .
git commit -m "fix: Address quality gate violations"
git push
```

### Scenario 4: Test Failures

**Expected**:
1. Setup and quality gates pass
2. Test job fails with specific test failures
3. Workflow marked as failed

**To fix**:
```bash
# Run tests locally with services
docker-compose -f docker-compose.test.yml up -d
mix test
docker-compose -f docker-compose.test.yml down

# Fix failing tests
# Push again
```

---

## Service Health Verification

### TimescaleDB Health Check

**In workflow (automatic)**:
```yaml
healthcheck:
  test: pg_isready
  interval: 10s
  timeout: 5s
  retries: 5
```

**Manual verification** (if workflow logs show issues):
```bash
# Check PostgreSQL is responding
pg_isready -h localhost -p 5432

# Check TimescaleDB extension
psql -h localhost -U postgres -c "SELECT extname FROM pg_extension WHERE extname = 'timescaledb';"
```

### Meilisearch Health Check

**In workflow (automatic)**:
```yaml
healthcheck:
  test: curl -f http://localhost:7700/health
  interval: 10s
  timeout: 5s
  retries: 5
```

**Manual verification**:
```bash
# Check Meilisearch health endpoint
curl http://localhost:7700/health

# Expected response:
# {"status":"available"}
```

---

## Artifacts Generated

After each workflow run, the following artifacts are available for download:

| Artifact | Retention | Description |
|----------|-----------|-------------|
| `build-artifacts` | 1 day | Compiled dependencies and build cache |
| `test-results` | 7 days | Test execution results and coverage |
| `documentation` | 30 days | Updated knowledge index and catalogs |
| `production-build` | 7 days | Production build output (main/develop) |

**To download artifacts**:
1. Go to workflow run page
2. Scroll to "Artifacts" section at bottom
3. Click artifact name to download

---

## Troubleshooting

### Workflow Not Starting

**Symptoms**: No workflow appears after push

**Checks**:
```bash
# 1. Verify you pushed to the correct branch
git branch --show-current
git log --oneline -1

# 2. Check if the workflow file exists and is valid
cat .github/workflows/ci.yml | head -20

# 3. Verify GitHub Actions is enabled
# Go to: Settings → Actions → General → Allow all actions
```

### Service Connection Timeouts

**Symptoms**: Tests fail with "connection refused" or timeout errors

**Solution**:
- Check service health in workflow logs
- Services should show "Healthy" status before tests run
- If health checks are failing, check service configuration

### Quality Gates Failing

**Symptoms**: Compilation or Credo jobs fail

**Solution**:
```bash
# Run the exact same commands locally
MIX_ENV=dev mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted

# Fix issues, then push again
```

### Caching Issues

**Symptoms**: Setup job takes too long even with unchanged dependencies

**Solution**:
1. Go to Actions → Caches
2. Find cache key matching your OS and mix.lock hash
3. Delete cache
4. Re-run workflow

### Permission Errors

**Symptoms**: Workflow fails with permission errors

**Check**:
```yaml
# Workflow permissions are set in ci.yml
permissions:
  contents: read       # ✅ Required
  pull-requests: write # ✅ Required for PR comments
  checks: write        # ✅ Required for check runs
  packages: write      # ✅ Required for Docker push
```

---

## Manual Workflow Trigger

If you need to manually trigger the workflow:

**Via GitHub UI**:
1. Go to https://github.com/korczis/prismatic-platform/actions
2. Click "CI/CD Pipeline" in left sidebar
3. Click "Run workflow" button (top right)
4. Select branch
5. Click "Run workflow"

**Via GitHub CLI**:
```bash
# Install GitHub CLI
# https://cli.github.com/

# Trigger workflow
gh workflow run ci.yml --ref your-branch-name

# Watch workflow run
gh run watch
```

---

## Monitoring Workflow Status

### Real-time Monitoring

**During development**:
```bash
# Install GitHub CLI
gh run list --workflow=ci.yml --limit 5

# Watch latest run
gh run watch

# View run details
gh run view --log
```

### Notifications

**Email notifications** (default):
- GitHub sends email on workflow failure
- Configure in: Settings → Notifications → Actions

**Slack/Discord/etc**:
- Add webhook steps to workflow
- See GitHub Actions marketplace for integrations

### Status Badges

**Add to README.md**:
```markdown
[![CI/CD Pipeline](https://github.com/korczis/prismatic-platform/workflows/CI%2FCD%20Pipeline/badge.svg)](https://github.com/korczis/prismatic-platform/actions)
```

**Badge shows**:
- ✅ Green: Last run passed
- ❌ Red: Last run failed
- ⚪ Gray: No runs yet

---

## Performance Benchmarks

**Expected run times** (with cache):

| Stage | Duration | Notes |
|-------|----------|-------|
| Setup | 30-60s | Faster with cache |
| Quality Gates | 2-3 min | Parallel execution |
| Unit Tests | 3-5 min | With services |
| Integration Tests | 3-5 min | With services |
| Build | 2-3 min | main/develop only |
| Total | 10-15 min | Full pipeline |

**Without cache** (first run):
- Setup: 2-3 minutes
- Total: 15-20 minutes

---

## Success Criteria

✅ **Workflow starts automatically** within 10 seconds of push
✅ **All quality gates pass** (8-9 jobs depending on branch)
✅ **Tests complete successfully** with services connected
✅ **Artifacts uploaded** (build-artifacts, test-results, documentation)
✅ **Status badge shows green** in README
✅ **Email notification sent** only on failure

---

## Next Steps After Verification

### 1. Add Status Badge to README
```bash
# Edit README.md and add:
[![CI/CD Pipeline](https://github.com/korczis/prismatic-platform/workflows/CI%2FCD%20Pipeline/badge.svg)](https://github.com/korczis/prismatic-platform/actions)
```

### 2. Configure Branch Protection Rules
```
Settings → Branches → Add rule
- Branch name pattern: main
- Require status checks to pass before merging
- Select: "quality-gates-summary"
```

### 3. Enable Notifications
```
Settings → Notifications → Actions
- ✅ Send notifications for workflow failures
- ✅ Send notifications for workflow success (optional)
```

### 4. Review First Workflow Run
- Check all jobs completed successfully
- Verify artifacts were uploaded
- Review logs for any warnings

---

## References

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Workflow File](.github/workflows/ci.yml)
- [Workflow README](.github/workflows/README.md)
- [Platform CLAUDE.md](../CLAUDE.md)
- [Quality Gates Guide](../.claude/docs/QUALITY_GATES.md)

---

## Conclusion

The GitHub CI/CD pipeline is **fully automated** and will run on every push to `main`, `develop`, or `claude/**` branches. No manual intervention is required.

**Verification Checklist**:
- ✅ Workflow file in `.github/workflows/ci.yml`
- ✅ Triggers configured for push and PR events
- ✅ Services (TimescaleDB + Meilisearch) configured
- ✅ Quality gates enforced
- ✅ Tests run with services
- ✅ Artifacts uploaded
- ✅ Permissions configured

**Ready for production!** 🚀

---

**Last Updated**: 2025-11-16
**Status**: Production Ready

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
