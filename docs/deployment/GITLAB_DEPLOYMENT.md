# GitLab CI/CD Deployment Guide

**Version**: 2.0.0
**Last Updated**: 2025-11-14
**Status**: Production Ready

## Overview

This guide covers the complete GitLab CI/CD deployment setup for the Prismatic Platform, including pipeline configuration, API integration, and automated deployment workflows.

## Table of Contents

1. [Quick Start](#quick-start)
2. [Configuration](#configuration)
3. [Pipeline Architecture](#pipeline-architecture)
4. [API Integration](#api-integration)
5. [Deployment Workflows](#deployment-workflows)
6. [Troubleshooting](#troubleshooting)
7. [Best Practices](#best-practices)

---

## Quick Start

### 1. Set Up GitLab Tokens

```bash
# Get your GitLab Personal Access Token
# Visit: https://gitlab.com/-/profile/personal_access_tokens
# Required scopes: api, read_api, read_repository, write_repository

export GITLAB_API_TOKEN="your-personal-access-token"
export GITLAB_PROJECT_ID="12345678"  # Found in GitLab project settings
export GITLAB_API_URL="https://gitlab.com/api/v4"  # Optional, defaults to gitlab.com
```

### 2. Verify Configuration

```bash
# Using Mix task
mix gitlab.project

# Using shell script
./scripts/gitlab-deploy.sh staging status
```

### 3. Trigger a Pipeline

```bash
# Using Mix task
mix gitlab.trigger develop

# Using shell script
./scripts/gitlab-deploy.sh staging trigger develop
```

---

## Configuration

### Environment Variables

| Variable | Required | Description | Example |
|----------|----------|-------------|---------|
| `GITLAB_API_TOKEN` | Yes | Personal or project access token | `glpat-xxxxxxxxxxxx` |
| `GITLAB_PROJECT_ID` | Yes | Numeric project ID | `12345678` |
| `GITLAB_API_URL` | No | GitLab API base URL | `https://gitlab.com/api/v4` |

### GitLab Project Settings

1. **Navigate to** Settings → CI/CD → Variables
2. **Add the following protected variables:**

| Variable | Value | Protected | Masked | Description |
|----------|-------|-----------|--------|-------------|
| `FLY_API_TOKEN` | `fo1_...` | Yes | Yes | Fly.io deployment token |
| `MCP_API_KEY` | `...` | Yes | Yes | MCP API authentication key |
| `DATABASE_URL` | `postgres://...` | Yes | Yes | Production database URL |
| `SECRET_KEY_BASE` | `...` | Yes | Yes | Phoenix secret key base |

### Docker Image Configuration

The `.gitlab-ci.yml` file uses the official Elixir Docker image:

```yaml
default:
  image: elixir:1.16-otp-26  # Official Elixir 1.16 with Erlang/OTP 26
```

**Why this image?**
- ✅ Official Elixir image (maintained by Elixir team)
- ✅ Widely available and stable
- ✅ Simple tag format (no date stamps)
- ✅ Compatible with Elixir 1.16+ and Erlang 26+

---

## Pipeline Architecture

### Pipeline Stages

```
┌─────────┐   ┌─────────┐   ┌──────┐   ┌───────┐   ┌────────┐
│  Setup  │──▶│ Quality │──▶│ Test │──▶│ Build │──▶│ Deploy │
└─────────┘   └─────────┘   └──────┘   └───────┘   └────────┘
```

### Stage Details

#### 1. Setup (5-10 min)
- Install dependencies
- Compile dependencies
- Cache build artifacts

#### 2. Quality (10-15 min)
- Compile with zero warnings (dev/test/prod)
- Run Credo strict mode
- Check code formatting
- Memory safety validation
- Timing pattern checks
- TODO format validation

#### 3. Test (5-20 min)
- Run unit tests
- Run integration tests (optional)
- Generate coverage reports

#### 4. Build (5-10 min)
- Build production release
- Build Docker image (main branch only)
- Push to container registry

#### 5. Deploy (5-15 min)
- Deploy to staging (develop branch, manual)
- Deploy to production (main branch, manual)

### Quality Gates

All quality gates must pass before deployment:

```elixir
# Zero-warning compilation
mix compile --warnings-as-errors --force

# Strict code quality
mix credo --strict

# Code formatting
mix format --check-formatted

# All tests passing
mix test
```

---

## API Integration

### GitLab API Client

The platform includes a comprehensive GitLab API client at `lib/prismatic/gitlab_client.ex`.

#### Basic Usage

```elixir
# Get pipeline status
{:ok, pipeline} = Prismatic.GitLabClient.get_pipeline_status(12345)

# Trigger new pipeline
{:ok, pipeline} = Prismatic.GitLabClient.trigger_pipeline("develop")

# Monitor pipeline until completion
{:ok, result} = Prismatic.GitLabClient.wait_for_pipeline(12345)

# Get pipeline jobs
{:ok, jobs} = Prismatic.GitLabClient.get_pipeline_jobs(12345)

# Retry failed pipeline
{:ok, pipeline} = Prismatic.GitLabClient.retry_pipeline(12345)

# Cancel running pipeline
{:ok, pipeline} = Prismatic.GitLabClient.cancel_pipeline(12345)
```

### Mix Tasks

Use Mix tasks for command-line operations:

```bash
# Show latest pipeline status
mix gitlab.status main

# Trigger new pipeline
mix gitlab.trigger develop

# Monitor specific pipeline
mix gitlab.monitor 12345

# Retry failed pipeline
mix gitlab.retry 12345

# Cancel running pipeline
mix gitlab.cancel 12345

# Deploy to environment
mix gitlab.deploy staging

# Show project info
mix gitlab.project

# List pipeline jobs
mix gitlab.jobs 12345
```

### Shell Script

Use the deployment script for automation:

```bash
# Deploy to staging
./scripts/gitlab-deploy.sh staging deploy

# Check status
./scripts/gitlab-deploy.sh production status

# Monitor pipeline
./scripts/gitlab-deploy.sh staging monitor 12345

# Retry failed pipeline
./scripts/gitlab-deploy.sh staging retry 12345

# Cancel running pipeline
./scripts/gitlab-deploy.sh staging cancel 12345

# Trigger new pipeline
./scripts/gitlab-deploy.sh staging trigger develop
```

---

## Deployment Workflows

### Staging Deployment

```bash
# 1. Create feature branch
git checkout -b feature/new-feature

# 2. Make changes and commit
git add .
git commit -m "Add new feature"

# 3. Push to GitLab
git push origin feature/new-feature

# 4. Create merge request to develop
mix gitlab.mr create feature/new-feature develop "Add new feature"

# 5. Wait for pipeline to pass
mix gitlab.monitor <pipeline-id>

# 6. Merge to develop (triggers staging deployment)
# (Manual merge via GitLab UI)

# 7. Monitor staging deployment
./scripts/gitlab-deploy.sh staging monitor
```

### Production Deployment

```bash
# 1. Merge develop to main
git checkout main
git pull origin main
git merge develop

# 2. Tag release
git tag -a v1.2.3 -m "Release v1.2.3"
git push origin main --tags

# 3. Wait for pipeline to pass
mix gitlab.status main

# 4. Manual deployment to production
# (Trigger via GitLab UI or API)

# 5. Monitor production deployment
./scripts/gitlab-deploy.sh production monitor
```

### Rollback Procedure

```bash
# 1. Identify last good deployment
git log --oneline

# 2. Revert to previous commit
git revert <bad-commit-hash>

# 3. Push revert
git push origin main

# 4. Monitor rollback pipeline
mix gitlab.monitor <pipeline-id>

# Alternative: Use Fly.io rollback
fly deploy --strategy=rolling --config fly.production.toml
```

---

## Troubleshooting

### Common Issues

#### Issue 1: Docker Image Not Found

**Error:**
```
ERROR: manifest for hexpm/elixir:1.16.3-erlang-26.2.5.4-debian-bookworm-20250113 not found
```

**Solution:**
The image has been updated to use the official Elixir image:

```yaml
# Fixed in .gitlab-ci.yml:23
image: elixir:1.16-otp-26
```

**Why this works:**
- Official image is always available
- Simpler tag format
- Widely tested and stable

#### Issue 2: API Token Invalid

**Error:**
```
ERROR: 401 Unauthorized
```

**Solution:**
1. Verify token is set correctly:
   ```bash
   echo $GITLAB_API_TOKEN
   ```

2. Regenerate token with correct scopes:
   - Visit: https://gitlab.com/-/profile/personal_access_tokens
   - Required scopes: `api`, `read_api`, `read_repository`

3. Update environment variable:
   ```bash
   export GITLAB_API_TOKEN="glpat-new-token"
   ```

#### Issue 3: Pipeline Timeout

**Error:**
```
Pipeline monitoring timed out after 3600s
```

**Solution:**
1. Check if pipeline is stuck:
   ```bash
   mix gitlab.status main
   ```

2. Review failed jobs:
   ```bash
   mix gitlab.jobs <pipeline-id>
   ```

3. Cancel and retry:
   ```bash
   mix gitlab.cancel <pipeline-id>
   mix gitlab.trigger develop
   ```

#### Issue 4: Quality Gate Failures

**Error:**
```
Job failed: Compilation warnings found
```

**Solution:**
1. Run quality checks locally:
   ```bash
   mix clean
   mix compile --warnings-as-errors --force
   mix credo --strict
   mix format --check-formatted
   ```

2. Fix issues:
   ```bash
   mix format
   # Fix compilation warnings
   # Fix Credo issues
   ```

3. Verify fixes:
   ```bash
   mix compile --warnings-as-errors --force
   mix test
   ```

4. Commit and push:
   ```bash
   git add .
   git commit -m "Fix quality gate issues"
   git push
   ```

#### Issue 5: Deployment Failed

**Error:**
```
Deploy job failed with exit code 1
```

**Solution:**
1. Check deployment logs:
   ```bash
   ./scripts/gitlab-deploy.sh staging status
   ```

2. Verify Fly.io credentials:
   ```bash
   # In GitLab CI/CD Variables
   FLY_API_TOKEN should be set correctly
   ```

3. Check application health:
   ```bash
   fly status --config fly.staging.toml
   ```

4. Manual deployment:
   ```bash
   fly deploy --config fly.staging.toml
   ```

### Debug Mode

Enable debug logging for troubleshooting:

```bash
# For Mix tasks
MIX_ENV=dev mix gitlab.monitor 12345

# For shell script
export DEBUG=1
./scripts/gitlab-deploy.sh staging deploy
```

---

## Best Practices

### 1. Pipeline Optimization

- **Use caching** for dependencies and build artifacts
- **Parallelize jobs** where possible
- **Limit artifact size** to reduce storage costs
- **Use manual triggers** for production deployments

### 2. Security

- **Never commit tokens** to version control
- **Use protected variables** for sensitive data
- **Enable branch protection** for main/develop
- **Require approvals** for production deployments

### 3. Monitoring

- **Monitor pipeline duration** and optimize slow jobs
- **Set up notifications** for failed pipelines
- **Review failed jobs** immediately
- **Track deployment frequency** and success rate

### 4. Quality Gates

- **Enforce zero warnings** in all environments
- **Run strict Credo** checks
- **Maintain test coverage** above 80%
- **Use pre-commit hooks** for local validation

### 5. Deployment Strategy

- **Deploy to staging first** always
- **Test in staging** before production
- **Use manual triggers** for production
- **Have rollback plan** ready
- **Monitor metrics** after deployment

---

## Integration with Platform

### AIAD Integration

The GitLab deployment system integrates with the AIAD standard:

```bash
# Index AIAD entities (includes GitLab agents)
./.aiad/bin/aiad index

# View GitLab agents
cat .aiad/agents/gitlab-*.agent.md
```

### MCP Integration

GitLab operations can be triggered via MCP:

```elixir
# Via MCP Blackboard
PrismaticMcp.Blackboard.write("deployment:trigger", %{
  environment: "staging",
  branch: "develop"
})
```

### Phoenix Integration

Monitor deployments from Phoenix dashboard:

```
http://localhost:4000/admin/deployments
http://localhost:4000/admin/pipelines
```

---

## Metrics and Monitoring

### Pipeline Metrics

Track the following metrics:

- **Pipeline duration** - Target: <20 minutes
- **Success rate** - Target: >95%
- **Quality gate pass rate** - Target: 100%
- **Deployment frequency** - Track trends

### Alerts

Set up alerts for:

- Failed pipelines on main/develop
- Long-running pipelines (>30 min)
- Failed deployments
- Quality gate violations

---

## Resources

### Documentation

- [GitLab CI/CD Documentation](https://docs.gitlab.com/ee/ci/)
- [GitLab API Documentation](https://docs.gitlab.com/ee/api/)
- [Fly.io Deployment Guide](https://fly.io/docs/elixir/getting-started/)
- [Platform CLAUDE.md](../../CLAUDE.md)

### Scripts and Tools

- **API Client**: `lib/prismatic/gitlab_client.ex`
- **Mix Tasks**: `lib/mix/tasks/gitlab.ex`
- **Shell Script**: `scripts/gitlab-deploy.sh`
- **Pipeline Config**: `.gitlab-ci.yml`

### Support

- **GitLab Issues**: Use project issue tracker
- **Deployment Issues**: Check Fly.io dashboard
- **Quality Issues**: Run `mix quality.gates`

---

## Changelog

### Version 2.0.0 (2025-11-14)

- ✅ Fixed Docker image issue (switched to `elixir:1.16-otp-26`)
- ✅ Implemented comprehensive GitLab API client
- ✅ Created Mix tasks for GitLab operations
- ✅ Added deployment automation script
- ✅ Documented complete deployment workflow
- ✅ Added troubleshooting guide
- ✅ Integrated with AIAD and MCP systems

### Version 1.0.0 (2025-11-13)

- Initial GitLab CI/CD setup
- Basic pipeline configuration
- Quality gates integration

---

**Maintained by**: Prismatic Platform Team
**Last Reviewed**: 2025-11-14
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
