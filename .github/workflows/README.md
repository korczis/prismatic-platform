# GitHub Actions Workflows

## Overview

This directory contains GitHub Actions workflows for the Prismatic Platform CI/CD pipeline.

## Workflows

### 1. **ci.yml** - Main CI/CD Pipeline ⭐

**NEW**: Comprehensive CI/CD pipeline inspired by GitLab CI configuration.

**Triggers**:
- Push to `main`, `develop`, `claude/**` branches
- Pull requests to `main`, `develop`
- Manual dispatch

**Jobs**:
- ✅ **Setup** - Dependency installation and caching
- ✅ **Quality Gates** - Compilation (dev/test/prod), Credo, formatting, memory safety, timing patterns, TODO triage
- ✅ **Documentation** - Automated knowledge index updates
- ✅ **Tests** - Unit and integration tests with PostgreSQL and Meilisearch
- ✅ **Build** - Production builds and Docker images
- ✅ **Security** - Security audits and dependency checks

**Services Used**:
- PostgreSQL (timescale/timescaledb:latest-pg17)
- Meilisearch (getmeili/meilisearch:v1.5)

### 2. **scheduled.yml** - Scheduled Maintenance ⭐

**NEW**: Weekly maintenance tasks.

**Schedule**: Every Sunday at midnight UTC

**Jobs**:
- 🔒 **Security Audit** - Weekly security audit
- 📦 **Dependency Check** - Check for outdated dependencies
- 📚 **Documentation Archive** - Archive old sessions and reports

### 3. **quality-gates.yml** - Zero Warning Enforcement

**Existing workflow** - Enhanced static analysis and quality gates.

**Features**:
- Zero warning compilation (dev/test/prod)
- Credo strict mode
- Static analysis (memory safety, timing patterns, guard functions, TODO format)
- Hygiene scanning
- Phoenix server verification

### 4. **deploy-flyio.yml** - Fly.io Deployment

**Existing workflow** - Deployment to Fly.io.

### 5. **feature-day.yml** - Feature Day Automation

**Existing workflow** - Automated feature day tasks.

### 6. **fly-deploy.yml** - Fly Deployment

**Existing workflow** - Simplified Fly.io deployment.

### 7. **rust.yml** - Rust Components

**Existing workflow** - Rust component builds and tests.

## Workflow Comparison: GitHub Actions vs GitLab CI

| Feature | GitHub Actions | GitLab CI |
|---------|----------------|-----------|
| **Dependency Caching** | ✅ actions/cache@v4 | ✅ cache: paths |
| **Quality Gates** | ✅ ci.yml + quality-gates.yml | ✅ quality: stage |
| **Unit Tests** | ✅ ci.yml | ✅ test:unit |
| **Integration Tests** | ✅ ci.yml | ✅ test:integration |
| **Docker Build** | ✅ ci.yml | ✅ build:docker |
| **Documentation** | ✅ ci.yml | ✅ documentation:* |
| **Security Audit** | ✅ scheduled.yml | ✅ security:audit |
| **Scheduled Jobs** | ✅ scheduled.yml | ✅ schedule trigger |
| **Artifact Storage** | ✅ upload-artifact@v4 | ✅ artifacts: |
| **Service Containers** | ✅ services: | ✅ services: |

## Usage

### Running Workflows Locally

While you can't run GitHub Actions locally, you can simulate the steps:

```bash
# Quality gates
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors --force
MIX_ENV=prod mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted

# Tests (requires services)
./scripts/start-services.sh
mix ecto.create && mix ecto.migrate
mix test
```

### Triggering Manual Workflows

1. Go to **Actions** tab in GitHub
2. Select workflow (e.g., "CI/CD Pipeline")
3. Click **Run workflow**
4. Select branch
5. Click **Run workflow** button

### Viewing Workflow Results

- **Actions Tab**: See all workflow runs
- **Checks**: See results on pull requests
- **Artifacts**: Download build artifacts and reports

## Quality Gates

All workflows enforce strict quality gates:

1. **Zero Warnings** - Compilation must pass with `--warnings-as-errors`
2. **Credo Strict** - All Credo checks must pass
3. **Code Formatting** - Code must be properly formatted
4. **Memory Safety** - No `String.to_atom/1` in production code
5. **Timing Patterns** - No `Process.sleep/1` in lib/
6. **TODO Format** - All TODOs must have ticket references

## Artifacts

Workflows generate various artifacts:

| Artifact | Workflow | Description |
|----------|----------|-------------|
| **build-artifacts** | ci.yml | Dependencies and build cache |
| **test-results** | ci.yml | Test execution results |
| **documentation** | ci.yml | Knowledge index updates |
| **production-build** | ci.yml | Production build output |
| **static-analysis-report** | quality-gates.yml | Static analysis results |
| **documentation-archives** | scheduled.yml | Archived sessions/reports |

## Badges

Add these badges to your README.md:

```markdown
[![CI/CD Pipeline](https://github.com/korczis/prismatic-platform/workflows/CI%2FCD%20Pipeline/badge.svg)](https://github.com/korczis/prismatic-platform/actions)

[![Quality Gates](https://github.com/korczis/prismatic-platform/workflows/Quality%20Gates%20-%20Zero%20Warning%20Enforcement/badge.svg)](https://github.com/korczis/prismatic-platform/actions)
```

## Configuration

### Secrets

Required secrets in repository settings:

- `GITHUB_TOKEN` - Auto-provided by GitHub
- (Optional) `FLY_API_TOKEN` - For Fly.io deployments

### Environment Variables

All workflows use consistent environment variables:

```yaml
env:
  ELIXIR_VERSION: '1.17'
  OTP_VERSION: '27'
  MIX_ENV: test
  DATABASE_URL: postgres://postgres:postgres@localhost:5432/prismatic_test
  MEILISEARCH_HOST: http://localhost:7700
```

## Troubleshooting

### Cache Issues

Clear workflow caches:

1. Go to **Actions** → **Caches**
2. Delete problematic cache
3. Re-run workflow

### Service Connection Failures

Check service health in workflow logs:

```yaml
- name: Wait for PostgreSQL
  run: |
    until pg_isready -h localhost -p 5432; do
      sleep 1
    done
```

### Quality Gate Failures

Run locally first:

```bash
# Check what will fail
mix compile --warnings-as-errors
mix credo --strict

# Fix issues
mix format
```

## Maintenance

### Updating Elixir/OTP Versions

Update in all workflow files:

```yaml
env:
  ELIXIR_VERSION: '1.17'  # Update this
  OTP_VERSION: '27'        # Update this
```

### Adding New Quality Gates

1. Add job to `ci.yml` under "Quality Gates" section
2. Add job dependency to `quality-gates-summary`
3. Update this README
4. Test locally first

### Scheduled Job Frequency

Modify cron schedule in `scheduled.yml`:

```yaml
schedule:
  - cron: '0 0 * * 0'  # Weekly on Sunday
```

## References

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [erlef/setup-beam](https://github.com/erlef/setup-beam)
- [Platform Documentation](../README.md)
- [Quality Gates](../.claude/docs/QUALITY_GATES.md)
