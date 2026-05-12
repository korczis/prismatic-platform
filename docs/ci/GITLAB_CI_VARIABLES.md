# GitLab CI/CD Variables Reference

**Audience**: Platform operators configuring GitLab project/group settings
**Doctrine**: SEAL (security), CZE (Czech-language excellence in narrative)
**Last revised**: 2026-05-12 (ARCHER SUPREME mission)

> 🇨🇿 Tento dokument popisuje proměnné, které GitLab CI očekává v Project/Group
> Settings → CI/CD → Variables. Hodnoty se nikdy nepushují do repa.
> Lokální vývoj používá `.envrc.local` (gitignored).

## Variable categories

### 1. Built-in CI variables (provided by GitLab — no setup needed)

`CI_*` family: `CI_COMMIT_BRANCH`, `CI_COMMIT_SHA`, `CI_COMMIT_SHORT_SHA`,
`CI_COMMIT_TAG`, `CI_DEFAULT_BRANCH`, `CI_JOB_ID`, `CI_JOB_NAME`,
`CI_MERGE_REQUEST_*`, `CI_NODE_INDEX`, `CI_PIPELINE_ID`, `CI_PIPELINE_SOURCE`,
`CI_REGISTRY_IMAGE`, `CI_REPOSITORY_URL`, `CI_ENVIRONMENT_NAME`.

These are populated by the GitLab runner and need no configuration.

### 2. Inline test placeholders (defined in `.gitlab-ci.yml`)

These are NOT secrets — they are deliberately weak test values defined inline so
test jobs are deterministic. Do NOT override them in GitLab settings (overrides
will leak into logs):

| Variable | Inline value | Purpose |
|----------|-------------|---------|
| `MIX_ENV` | `test` | Elixir env for CI |
| `POSTGRES_DB` | `prismatic_test` | Test database name |
| `POSTGRES_USER` | `postgres` | Test database user |
| `POSTGRES_PASSWORD` | `postgres` | Test database password |
| `DATABASE_URL` | `ecto://postgres:postgres@postgres/prismatic_test` | Ecto repo URL |
| `MEILISEARCH_HOST` | `http://meilisearch:7700` | Test search backend |
| `MEILISEARCH_API_KEY` | `test-master-key` | Test search auth |
| `SECRET_KEY_BASE` | (64-byte test value) | Phoenix session key |
| `MCP_API_KEY` | `test-mcp-token-...` | MCP test auth |
| `OPENAI_API_KEY` | `test-api-key` | Disable real OpenAI calls |
| `ANTHROPIC_API_KEY` | `test-api-key` | Disable real Anthropic calls |

### 3. Resource constraints (added 2026-05-12)

Set globally in `.gitlab-ci.yml` to prevent EXLA NIF C++ compile from
OOM-killing on `saas-linux-medium-amd64` (~4 GB RAM):

| Variable | Value | Purpose |
|----------|-------|---------|
| `MAKEFLAGS` | `-j2` | Cap C++ compile parallelism |
| `EXLA_BUILD` | `false` | Use precompiled NIF (avoid `cc1plus` OOM) |
| `XLA_BUILD` | `false` | Use precompiled XLA extension |
| `EXLA_TARGET` | `cpu` | No GPU on saas runner |

### 4. Deploy / release secrets (must be set in GitLab project/group settings)

These power the gated heavy includes (`deploy.yml`, `release.yml`,
`enterprise-pipeline.yml`, `chatgpt-sync.yml`). Push pipelines do NOT consume
them — the includes are gated to schedule/web/api/tag triggers.

**All MUST be Protected + Masked** unless noted otherwise.

| Variable | Required for | Scope | Protected | Masked | Type |
|----------|-------------|-------|-----------|--------|------|
| `DOCKERHUB_USERNAME` | docker-k8s-deploy | deploy | yes | no | String (~10 chars) |
| `DOCKERHUB_TOKEN` | docker-k8s-deploy | deploy | yes | yes | String (~36 chars; `dckr_pat_*`) |
| `DOCKERHUB_REPOSITORY` | docker-k8s-deploy | deploy | yes | no | String (`org/repo` form) |
| `FLY_API_TOKEN` | deploy.yml + blue-green-deploy | deploy | yes | yes | String (~60+ chars; `FlyV1 ...`) |
| `FLY_APP` | Fly default app | deploy | yes | no | String |
| `FLY_APP_NAME` | Fly app override | deploy | yes | no | String |
| `FLY_STAGING_APP_NAME` | staging deploy | deploy | yes | no | String |
| `FLY_REVIEW_APP` | review-apps | review | no | no | String |
| `FLY_CONFIG` | Fly config path | deploy | no | no | String (e.g., `fly.toml`) |
| `FLY_ORG` | Fly organization | deploy | no | no | String |
| `FLY_REGION` | Fly default region | deploy | no | no | String (e.g., `fra`) |
| `K8S_DEPLOYMENT` | docker-k8s-deploy | deploy | yes | no | String |
| `S3_URL` | release.yml asset upload | deploy | no | no | URL |
| `SSH_PRIVATE_KEY` | deploy.yml SSH access | deploy | yes | yes | PEM block (multi-line; use File-type variable) |
| `DEPLOY_WEBHOOK_URL` | post-deploy notification | deploy | yes | no | URL |
| `DEPLOY_WEBHOOK_TOKEN` | post-deploy notification | deploy | yes | yes | String |
| `HEALTH_URL` | post-deploy verification | verify | no | no | URL |
| `PROD_URL` | post-deploy verification | verify | no | no | URL |
| `REVIEW_DATABASE_URL` | review-apps.yml | review | yes | yes | URL with credentials |
| `SLACK_WEBHOOK_URL` | notifications | post | yes | yes | URL with secret hash |
| `EMAIL_WEBHOOK_URL` | notifications | post | yes | yes | URL with secret token |
| `METRICS_WEBHOOK_URL` | notifications | post | yes | yes | URL with secret token |
| `GITLAB_TOKEN` | auto-version-bump | .post | yes | yes | Project access token (api scope) |

## Setup checklist

For a fresh clone of this repo wanting to deploy:

```bash
# 1. Verify no env-bypass variables are set locally:
env | grep -E '^(SKIP_|NO_VERIFY|BYPASS_|FORCE_PUSH|DISABLE_)' || echo "OK: no bypass env"

# 2. Verify your GitLab token (read-only check):
glab auth status   # should report logged-in

# 3. Inspect masked variables visible to your role:
glab api "projects/korczis%2Fprismatic-platform/variables" 2>/dev/null \
  | jq -r '.[] | "\(.key)\tprotected=\(.protected)\tmasked=\(.masked)"'
```

## What this repo does NOT do

- Does NOT enable `--no-verify` for any reason. Pipelines have a dedicated
  scanner (`no-verify-codebase-scan` job) that flags real `--no-verify`
  invocations in shell scripts. False positives in documentation contexts
  (echo/printf/markdown bullets/comments) are excluded by line-shape rules
  added 2026-05-12.
- Does NOT inline real secrets in `.gitlab-ci.yml`. Only deterministic test
  placeholders are inline (see category 2 above).
- Does NOT mass-import `.envrc.local` content into CI. Local secrets stay local.
- Does NOT skip masking for sensitive variables. If a value has the shape of a
  secret (token/key/password/private-key) it MUST be Masked.

## Failure modes

| Symptom | Likely missing variable |
|---------|------------------------|
| `auto-version-bump` fails with 401/403 | `GITLAB_TOKEN` (needs API + write_repo scope) |
| Fly deploy fails with `Could not find an app` | `FLY_APP` / `FLY_APP_NAME` |
| Docker push fails with `unauthorized` | `DOCKERHUB_USERNAME` + `DOCKERHUB_TOKEN` |
| Slack notification missing | `SLACK_WEBHOOK_URL` |
| EXLA cc1plus killed at ~5 min | resource constraints (category 3) — should already be set |

## Related docs

- `tmp/reports/gitlab_ci_inventory.md` — full CI surface inventory
- `tmp/reports/gitlab_ci_failures.md` — known failure traces
- `tmp/reports/gitlab_ci_env_requirements.md` — masked credential audit
- `tmp/reports/gitlab_ci_final.md` — ARCHER SUPREME mission final report
- `.aiad/policies/team-no-bypass-doctrine.policy.md` — TEAM doctrine
