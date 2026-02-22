# GitLab CI/CD Overview

**Prismatic Platform - Unified CI/CD Pipeline**

This document describes the GitLab CI/CD pipeline structure and how it aligns with the local developer workflow.

---

## Pipeline Architecture

```
.gitlab-ci.yml                 # Main entry point
├── .gitlab-ci/templates.yml   # Reusable templates (base, cache, services, rules)
├── .gitlab-ci/quality.yml     # Quality gates (format, compile, credo, test)
├── .gitlab-ci/test.yml        # Parallel test execution
└── .gitlab-ci/deploy.yml      # Canary deployment with auto-rollback
```

---

## Stages

```
quality  →  test  →  build  →  deploy
```

| Stage | Purpose |
|-------|---------|
| `quality` | Format, compile, Credo, basic tests |
| `test` | Parallel unit tests, integration, contract |
| `build` | Docker image build |
| `deploy` | Canary → Production with health gates |

---

## Jobs Summary

### Quality Stage (Required for Merge)

| Job | Trigger | Command | Description |
|-----|---------|---------|-------------|
| `quality:check` | MR + main | `mix check.precommit` | Same as `just precommit` |
| `quality:ci` | main only | `mix check.ci` | Same as `just ci` |
| `quality:dialyzer` | MR + main | `mix dialyzer` | Static analysis (non-blocking) |

### Test Stage

| Job | Trigger | Command | Description |
|-----|---------|---------|-------------|
| `test:unit:1` | MR + main | `mix test --only unit --partitions 4 --partition 1` | Parallel unit tests |
| `test:unit:2` | MR + main | `mix test --only unit --partitions 4 --partition 2` | Parallel unit tests |
| `test:unit:3` | MR + main | `mix test --only unit --partitions 4 --partition 3` | Parallel unit tests |
| `test:unit:4` | MR + main | `mix test --only unit --partitions 4 --partition 4` | Parallel unit tests |
| `test:integration` | main + changes | `mix test --only integration` | Integration tests |
| `test:contract` | main + changes | `mix test --only contract` | Contract tests |
| `test:stale` | MR only | `mix test --stale` | Fast feedback on changed code |

### Build Stage

| Job | Trigger | Command | Description |
|-----|---------|---------|-------------|
| `build:docker` | main (auto) / MR (manual) | Docker buildx | Build & push container image |

### Deploy Stage

| Job | Trigger | Command | Description |
|-----|---------|---------|-------------|
| `deploy:canary` | main (auto) | `flyctl deploy` | Deploy canary (10%) |
| `deploy:production` | main (after canary) | `flyctl scale` | Promote to full production |
| `deploy:rollback` | on failure | `flyctl rollback` | Auto-rollback on health failure |

---

## Command Equivalence (Local ↔ CI)

```
┌─────────────────────────────────────────────────────────────────┐
│                    UNIFIED WORKFLOW                              │
├─────────────────┬────────────────────┬──────────────────────────┤
│     Local       │      CI Job        │      What It Runs        │
├─────────────────┼────────────────────┼──────────────────────────┤
│ just precommit  │ quality:check      │ format, compile, credo,  │
│ mix check.pre.. │                    │ test                     │
├─────────────────┼────────────────────┼──────────────────────────┤
│ just ci         │ quality:ci         │ format, compile, credo,  │
│ mix check.ci    │                    │ test --cover, audit      │
├─────────────────┼────────────────────┼──────────────────────────┤
│ just test-all   │ test:unit:1-4      │ mix test (parallel)      │
│ mix test.all    │                    │                          │
└─────────────────┴────────────────────┴──────────────────────────┘
```

---

## What Runs When

### On Merge Request (MR)

```
quality:check     ────┐
quality:dialyzer  ────┼──→ test:unit:1-4 ──→ test:stale
                      │
                      └──→ build:docker (manual)
```

### On Push to `main`

```
quality:check     ────┐
quality:ci        ────┼──→ test:unit:1-4      ──→ build:docker
quality:dialyzer  ────┤    test:integration        │
                      │    test:contract           ▼
                      │                       deploy:canary
                      │                            │
                      │                            ▼
                      │                       deploy:production
                      │                            │
                      │                       (on failure)
                      │                            ▼
                      └───────────────────→ deploy:rollback
```

---

## Required Jobs for Merge

The following jobs must pass before merging to `main`:

1. **`quality:check`** - Format, compile with warnings-as-errors, Credo, tests
2. **`test:unit:*`** - All 4 parallel unit test partitions

Optional (non-blocking):
- `quality:dialyzer` - Static analysis (allow_failure: true)

---

## Templates

Reusable templates in `.gitlab-ci/templates.yml`:

| Template | Purpose |
|----------|---------|
| `.elixir_base` | Base Elixir image + setup |
| `.cache_deps` | Dependencies cache configuration |
| `.cache_plt` | Dialyzer PLT cache |
| `.services_database` | PostgreSQL + Meilisearch services |
| `.rules_mr_and_main` | Run on MR and main branch |
| `.rules_main_only` | Run only on main branch |
| `.rules_schedule` | Run on scheduled pipelines |

---

## Environment Variables

### Required (set in GitLab CI/CD Settings)

| Variable | Purpose |
|----------|---------|
| `FLY_API_TOKEN` | Fly.io deployment authentication |
| `CI_REGISTRY_PASSWORD` | Container registry push access |

### Provided by CI (automatic)

| Variable | Purpose |
|----------|---------|
| `CI_COMMIT_SHA` | Git commit hash |
| `CI_REGISTRY_IMAGE` | Container registry URL |
| `CI_DEFAULT_BRANCH` | Default branch name (main) |

### Test Environment (hardcoded)

| Variable | Value |
|----------|-------|
| `MIX_ENV` | test |
| `POSTGRES_DB` | prismatic_test |
| `DATABASE_URL` | ecto://postgres:postgres@postgres/prismatic_test |

---

## Deployment Flow

```
main branch push
      │
      ▼
┌─────────────┐
│   Canary    │  10% traffic, health checks
└─────────────┘
      │ healthy for 5 min
      ▼
┌─────────────┐
│ Production  │  Scale to 2 instances
└─────────────┘
      │ failure detected
      ▼
┌─────────────┐
│  Rollback   │  Auto-restore previous version
└─────────────┘
```

---

## Troubleshooting

### Pipeline fails immediately with no jobs

Check for YAML syntax errors:
```bash
# Via GitLab API
curl -s "https://gitlab.com/api/v4/projects/YOUR_PROJECT_ID/ci/lint?ref=main" \
  --header "PRIVATE-TOKEN: $GITLAB_PAT" | jq
```

### Jobs stuck in pending

- Check runner availability in GitLab Settings > CI/CD > Runners
- Verify shared runners are enabled

### Cache issues

Increment the cache key prefix in `.gitlab-ci/templates.yml`:
```yaml
prefix: "v5-deps-elixir-1.17-${MIX_ENV}"  # Bump v4 → v5
```

---

## Related Documentation

- [CLI Cheatsheet](CLI-CHEATSHEET.md) - Local developer commands
- [Justfile](../Justfile) - Local command wrappers
- [mix.exs](../mix.exs) - Canonical mix aliases

---

*Last Updated: 2025-11-29*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
