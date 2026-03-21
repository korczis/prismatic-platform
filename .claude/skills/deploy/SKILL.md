---
name: deploy
description: One-command deployment orchestration for Prismatic Platform to Fly.io with comprehensive pre-flight checks, intelligent error recovery, and automated health validation.
---

# /deploy - Fly.io Deployment

Deploy the Prismatic Platform to Fly.io (staging or production) with health validation.

## Infrastructure

| Resource | App Name | Region | Status Check |
|----------|----------|--------|-------------|
| **Production** | `prismatic-prod` | fra | `fly status --app prismatic-prod` |
| **Staging** | `prismatic-staging` | fra | `fly status --app prismatic-staging` |
| **Database** | `prismatic-db` | fra | `fly status --app prismatic-db` |
| **Promo Site** | GitHub Pages | - | `cd sites/promo && zola build` |

## Core Workflow

### Step 1: Pre-Flight Checks

Run in parallel:
```bash
fly status --app prismatic-prod          # Current state
fly releases --app prismatic-prod | head  # Recent releases
git log --oneline -3                      # What we're deploying
```

Verify:
- App is healthy (machines started, checks passing)
- No uncommitted changes that should be included
- Branch is pushed to remote

### Step 2: Determine Target

Parse user args to determine target:
- `/deploy` or `/deploy staging` -> `prismatic-staging`
- `/deploy production` or `/deploy prod` -> `prismatic-prod` (ask for confirmation)
- `/deploy promo` -> Zola promo site to GitHub Pages

### Step 3: Deploy to Fly.io

```bash
# Deploy (Fly.io builds from Dockerfile)
fly deploy --app <APP_NAME> --remote-only
```

The pre-push hook runs compilation + quality gates automatically.
Fly.io handles: Docker build, image push, blue-green rollout, health checks.

### Step 4: Post-Deploy Validation

```bash
# Health check
fly status --app <APP_NAME>

# Smoke test (4 endpoints)
just smoke-test <environment>

# Or manual:
curl -s https://prismatic-reality.com/api/health | jq .
curl -s https://prismatic-reality.com/ | head -5
```

### Step 5: Log Analysis (if issues)

```bash
# Fetch recent logs
fly logs --app <APP_NAME> | tail -50

# Check for errors
fly logs --app <APP_NAME> | grep -i error | tail -20
```

### Step 6: Rollback (if needed)

```bash
# List releases to find last good version
fly releases --app <APP_NAME>

# Rollback to specific version
fly deploy --app <APP_NAME> --image <PREVIOUS_IMAGE>
```

## Promo Site Deploy (GitHub Pages)

For changes to `sites/promo/` content (glossary, docs, etc.):

```bash
# 1. Build
cd sites/promo && zola build

# 2. Deploy to GitHub Pages
cd /private/tmp/prismatic-promo-fresh
# If .git missing: git init && git remote add origin git@github.com:korczis/prismatic-promo.git
rm -rf *
cp -r /Users/korczis/dev/prismatic-platform/sites/promo/public/* .
git add -A
git commit -m "Deploy promo site"
git push -f origin main
```

**Critical**: After ANY template change, rebuild TailwindCSS first:
```bash
cd sites/promo && npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify
```

## Decision Matrix

| Change Type | Deploy Target | Command |
|-------------|--------------|---------|
| Elixir/Phoenix code | Fly.io (staging first) | `fly deploy --app prismatic-staging` |
| LiveView / controllers | Fly.io production | `fly deploy --app prismatic-prod` |
| Promo site content | GitHub Pages | `cd sites/promo && zola build` + git push |
| Template / CSS changes | GitHub Pages (rebuild tailwind first) | See promo deploy above |
| Infrastructure only (hooks, scripts) | No deploy needed | Just push to GitLab |
| Mix tasks / config | Fly.io production | `fly deploy --app prismatic-prod` |

## Rules

- ALWAYS check `fly status` before deploying
- ALWAYS deploy to staging first for risky changes
- NEVER deploy without committed + pushed changes
- Ask for confirmation before production deploys
- If deploy fails, check logs before retrying
- Promo site: ALWAYS rebuild TailwindCSS after template changes

## Key Files

- `fly.toml` - Fly.io configuration
- `Dockerfile` - Production build definition
- `sites/promo/config.toml` - Zola promo site config
- `sites/promo/content` -> symlink to `apps/prismatic_web/priv/content`
- `justfile` - `just smoke-test`, `just production-status`

## Related Skills

- `commit` - Pre-deploy commit coordination
- `docker-ops` - Container operations
