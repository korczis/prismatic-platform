---
name: deploy
description: Deploy Prismatic Platform to Fly.io (staging/production), build the Docker image, deploy standalone Meilisearch, or roll back a bad release. Use for any deployment, container build, or production rollback task.
argument-hint: [staging | production | rollback | meilisearch | docker-build]
disable-model-invocation: true
---

# /deploy — Deployment & Release Hub

Single entry point for the Fly.io deploy pipeline, Docker builds, standalone Meilisearch
deployment, and production rollback. Absorbs the former `deploy-production`,
`deploy-meilisearch`, `docker-ops` and `rollback` skills. Human-invoked only — these
operations have irreversible external side effects.

## Subcommand routing

| Input | Action |
|-------|--------|
| `/deploy` or `/deploy staging` | Deploy STAGING |
| `/deploy production` | Deploy PRODUCTION (typed confirmation required) |
| `/deploy rollback` | ROLLBACK to previous release |
| `/deploy meilisearch` | Deploy standalone Meilisearch |
| `/deploy docker-build` | Local Docker image build only |

---

## STAGING / PRODUCTION

Real pipeline, defined in `justfile`:

```bash
just pre-deploy-validate                # quality gates + doctrine + security (scripts/validate-production.sh pre)
just deploy-validate staging            # full pipeline: pre-validate -> flyctl deploy -> post-validate
just deploy-production                  # production pipeline; asks for a typed "yes"
just post-deploy-validate production    # health + functional + performance checks
just smoke-test production              # quick check (scripts/validate-production.sh smoke)
just production-status                  # current prod health (same smoke check)
just deploy-dry-run staging             # preview without executing
```

Underlying `flyctl` calls used by these recipes:

```bash
flyctl deploy --app prismatic-prod --strategy rolling   # via deploy-validate / deploy-production
fly deploy --config fly.staging.toml                    # via `just deploy staging`
fly deploy --config fly.production.toml                 # via `just deploy production` (asks y/N)
```

Fly apps (from `fly.toml` / `fly.staging.toml` / `fly.production.toml`): production app is
`prismatic-prod` at `prismatic-platform.com`; staging is `prismatic-staging.fly.dev`.

### GO/NO-GO pre-flight

1. `fly status --app prismatic-prod` — machines `started`, health checks passing
2. `git status -s` — no uncommitted changes (warn if dirty)
3. Current branch pushed to remote

Stop and report if any check fails — do not proceed.

### Post-deploy verification

```bash
curl -sf https://prismatic-platform.com/health         # ApiController.health (deploy monitoring)
curl -sf https://prismatic-platform.com/health/live     # liveness probe
curl -sf https://prismatic-platform.com/health/ready     # readiness probe
fly status --app prismatic-prod
fly logs --app prismatic-prod | tail -30
```

Full health-endpoint and diagnostic detail lives in the `health` skill — load it for
system-health investigation beyond a post-deploy smoke check.

---

## ROLLBACK

```bash
just production-recover      # typed "yes" confirmation, then:
                              #   flyctl deploy --app prismatic-prod --rollback
                              # followed by a smoke test against production
```

Manual fallback if `production-recover` is unavailable:

```bash
fly releases --app prismatic-prod | head -5     # list recent releases
fly deploy --app prismatic-prod --image <PREVIOUS_IMAGE>
```

`just rollback` (bare) is a placeholder stub in the justfile — it only prints intent. Use
`just production-recover` for an actual rollback.

---

## DOCKER BUILD

Real multi-stage `Dockerfile` (repo root) stages: `deps` (fetch/compile deps) ->
`docs-build` (docs artifacts) -> `assets` (node:20-bookworm-slim, esbuild) -> `promo`
(promo site) -> `builder` (from `deps`, `MIX_ENV=prod` compile) -> `runtime` (minimal
runtime image).

```bash
docker build -t prismatic-platform .
docker run -p 4000:4000 prismatic-platform
```

Key paths: `Dockerfile`, `fly.toml`, `.dockerignore`, `.gitlab-ci.yml`.

---

## MEILISEARCH

Standalone Fly app backing OSINT full-text search (`fly.meilisearch.toml`):

```bash
fly apps create prismatic-meilisearch
fly volumes create meilisearch_data --size 10 --region fra --app prismatic-meilisearch
fly secrets set MEILI_MASTER_KEY=<key> --app prismatic-meilisearch
fly deploy -c fly.meilisearch.toml --remote-only
fly status --app prismatic-meilisearch
```

Connect the main app:

```bash
fly secrets set \
  MEILISEARCH_URL=http://prismatic-meilisearch.internal:7700 \
  MEILISEARCH_API_KEY=<same-key> \
  --app prismatic-prod
```

Verify:

```bash
curl http://prismatic-meilisearch.internal:7700/health
fly logs --app prismatic-meilisearch
```

---

## Rules

- ALWAYS run `just pre-deploy-validate` before any target.
- Production requires the pipeline's own typed confirmation — never script around it.
- If a deploy fails, check `fly logs` before retrying.
- Never deploy with uncommitted or unpushed changes.
- Do not invoke this skill automatically — deployment and rollback are human decisions.
