# GitLab CI/CD Quick Start Guide

**5-Minute Setup** | **Production Ready** | **Complete Integration**

## Prerequisites

- GitLab account with project access
- GitLab Personal Access Token
- Elixir 1.16+ and Erlang/OTP 26+ installed locally

---

## Step 1: Get GitLab Token (2 minutes)

1. Visit: https://gitlab.com/-/profile/personal_access_tokens
2. Create new token with name: `Prismatic CI/CD`
3. Select scopes:
   - ✅ `api`
   - ✅ `read_api`
   - ✅ `read_repository`
4. Click "Create personal access token"
5. **Copy the token** (you won't see it again!)

---

## Step 2: Configure Environment (1 minute)

```bash
# Add to your .env file (or export in terminal)
export GITLAB_API_TOKEN="glpat-***REMOVED***-here"
export GITLAB_PROJECT_ID="12345678"  # Found in GitLab project settings
export GITLAB_API_URL="https://gitlab.com/api/v4"  # Optional
```

**Find Your Project ID:**
- Go to your GitLab project
- Click Settings → General
- Look for "Project ID" (numeric value)

---

## Step 3: Verify Setup (30 seconds)

```bash
# Test the connection
mix gitlab.project

# Expected output:
# Project: your-namespace/prismatic-platform
# URL: https://gitlab.com/your-namespace/prismatic-platform
# Default Branch: main
# ...
```

---

## Step 4: Trigger Your First Pipeline (1 minute)

```bash
# Trigger pipeline on develop branch
mix gitlab.trigger develop

# Expected output:
# ✅ Pipeline triggered successfully!
# Pipeline #12345
# Status: pending
# Branch: develop
# ...
```

---

## Step 5: Monitor Pipeline (30 seconds)

```bash
# Monitor the pipeline (auto-updates every 5 seconds)
mix gitlab.monitor 12345

# Or use the shell script
./scripts/gitlab-deploy.sh staging monitor 12345
```

---

## Common Commands

### Pipeline Operations

```bash
# Show latest pipeline status
mix gitlab.status main

# Trigger new pipeline
mix gitlab.trigger develop

# Monitor until completion
mix gitlab.monitor <pipeline-id>

# Retry failed pipeline
mix gitlab.retry <pipeline-id>

# Cancel running pipeline
mix gitlab.cancel <pipeline-id>

# List pipeline jobs
mix gitlab.jobs <pipeline-id>
```

### Deployment Operations

```bash
# Deploy to staging
./scripts/gitlab-deploy.sh staging deploy

# Deploy to production
./scripts/gitlab-deploy.sh production deploy

# Check deployment status
./scripts/gitlab-deploy.sh staging status

# Monitor specific deployment
./scripts/gitlab-deploy.sh staging monitor <pipeline-id>
```

---

## Pipeline Stages Overview

```
Setup (5-10 min)
  ↓ Install dependencies, compile

Quality (10-15 min)
  ↓ Zero warnings, Credo, formatting, safety checks

Test (5-20 min)
  ↓ Unit tests, integration tests

Build (5-10 min)
  ↓ Production build, Docker image

Deploy (5-15 min)
  ↓ Staging or Production (manual trigger)
```

**Total Pipeline Time: ~30-60 minutes**

---

## Troubleshooting

### Issue: Token Invalid

```bash
# Check if token is set
echo $GITLAB_API_TOKEN

# Verify token works
mix gitlab.project
```

### Issue: Pipeline Failing

```bash
# Check pipeline status
mix gitlab.status main

# View failed jobs
mix gitlab.jobs <pipeline-id>

# Retry failed jobs
mix gitlab.retry <pipeline-id>
```

### Issue: Quality Gates Failing

```bash
# Run quality checks locally
mix clean
mix compile --warnings-as-errors --force
mix credo --strict
mix format --check-formatted
mix test

# Fix issues and commit
git add .
git commit -m "Fix quality issues"
git push
```

---

## What's Next?

### For Development
- Read: [Complete Deployment Guide](./GITLAB_DEPLOYMENT.md)
- Configure: GitLab CI/CD variables for staging
- Test: Deploy to staging environment

### For Production
- Set up: Protected variables in GitLab
- Configure: Production deployment credentials
- Plan: Deployment schedule and rollback procedures

### For Advanced Usage
- Explore: GitLab API client (`lib/prismatic/gitlab_client.ex`)
- Customize: Mix tasks (`lib/mix/tasks/gitlab.ex`)
- Automate: Deployment script (`scripts/gitlab-deploy.sh`)

---

## Quick Reference

### Environment Variables

| Variable | Required | Where to Get |
|----------|----------|--------------|
| `GITLAB_API_TOKEN` | Yes | https://gitlab.com/-/profile/personal_access_tokens |
| `GITLAB_PROJECT_ID` | Yes | GitLab project → Settings → General |
| `GITLAB_API_URL` | No | Defaults to `https://gitlab.com/api/v4` |

### Common Pipeline IDs

```bash
# Get latest pipeline ID for branch
PIPELINE_ID=$(mix gitlab.status develop | grep "Pipeline #" | awk '{print $2}' | tr -d '#')

# Use in commands
mix gitlab.monitor $PIPELINE_ID
```

### Script Locations

- **API Client**: `lib/prismatic/gitlab_client.ex`
- **Mix Tasks**: `lib/mix/tasks/gitlab.ex`
- **Shell Script**: `scripts/gitlab-deploy.sh`
- **Pipeline Config**: `.gitlab-ci.yml`
- **Full Documentation**: `docs/deployment/GITLAB_DEPLOYMENT.md`

---

## Support

- **Documentation**: [GITLAB_DEPLOYMENT.md](./GITLAB_DEPLOYMENT.md)
- **GitLab CI/CD Docs**: https://docs.gitlab.com/ee/ci/
- **Platform Guide**: [CLAUDE.md](../../CLAUDE.md)

---

**Ready to Deploy!** 🚀

Your GitLab CI/CD integration is now fully configured and ready to use.

**Next Step**: Try deploying to staging with `./scripts/gitlab-deploy.sh staging deploy`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
