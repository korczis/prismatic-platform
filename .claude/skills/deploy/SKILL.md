---
name: deploy
description: Deploy Prismatic Platform to Fly.io with 4-phase workflow (pre-flight, deploy, verify, report).
argument-hint: [staging | production | rollback]
allowed-tools: Bash, Read
version: 2.0.0
category: infrastructure
requires-user-input: false
interactive: false
---

<command-name>deploy</command-name>

# /deploy — Fly.io Deployment

Parse user args to determine target:
- `/deploy` or `/deploy staging` -> `prismatic-staging`
- `/deploy production` or `/deploy prod` -> `prismatic-prod` (**ask for confirmation first**)
- `/deploy rollback` -> rollback to previous release

Set `APP_NAME` and `DOMAIN` based on target:
- staging: `prismatic-staging` / `prismatic-staging.fly.dev`
- production: `prismatic-prod` / `prismatic-platform.com`

---

## Phase 1: PRE-FLIGHT

Run in parallel:
```bash
fly status --app <APP_NAME>
fly releases --app <APP_NAME> | head -5
git status -s
git log --oneline -3
```

**GO/NO-GO checks** (all must pass):
1. App machines are `started` with checks passing
2. No uncommitted changes (warn if dirty)
3. Current branch is pushed to remote

If any check fails, STOP and report. Do not proceed.

---

## Phase 2: DEPLOY

```bash
fly deploy --app <APP_NAME> --remote-only
```

Fly.io handles: Docker build, image push, blue-green rollout, health checks.

If deploy fails, check logs:
```bash
fly logs --app <APP_NAME> | tail -30
```

---

## Phase 3: VERIFY (5-point check)

Run these checks after deploy completes. ALL must pass:

```bash
# 1. Machines running
fly status --app <APP_NAME>

# 2. Health endpoint
curl -sf https://<DOMAIN>/api/health | jq .

# 3. Homepage loads
curl -sf -o /dev/null -w "%{http_code}" https://<DOMAIN>/

# 4. Recent logs clean
fly logs --app <APP_NAME> | tail -20

# 5. Version matches (check release list)
fly releases --app <APP_NAME> | head -3
```

If verification fails, suggest rollback:
```bash
fly releases --app <APP_NAME>  # Find previous version
fly deploy --app <APP_NAME> --image <PREVIOUS_IMAGE>
```

---

## Phase 4: REPORT

Output a summary:

```
DEPLOY REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Target:    <APP_NAME>
Version:   v<N>
Commits:   <last 3 commit summaries>

Check           Status
──────────────  ──────
Machines        PASS/FAIL
Health API      PASS/FAIL
Homepage        PASS/FAIL
Logs clean      PASS/FAIL
Version match   PASS/FAIL
──────────────  ──────

Result: [DEPLOY SUCCESS | DEPLOY FAILED - rollback recommended]
```

---

## Rollback

When `/deploy rollback` is invoked:
```bash
fly releases --app <APP_NAME> | head -5   # Show recent releases
# Ask user which version to rollback to, then:
fly deploy --app <APP_NAME> --image <SELECTED_IMAGE>
```

---

## Rules

- ALWAYS check `fly status` before deploying
- Ask for confirmation before production deploys
- NEVER deploy without committed + pushed changes
- If deploy fails, check logs before retrying

## Key Files

- `fly.toml` - Fly.io configuration
- `Dockerfile` - Production build
- `justfile` - `just smoke-test`, `just production-status`
