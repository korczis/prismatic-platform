# GitLab CI/CD - Prismatic Platform

## Overview

This directory contains modular GitLab CI/CD templates that follow the **Unified Developer Workflow** principle: CI runs the same commands as local development.

## Structure

```
.gitlab-ci.yml          # Main pipeline configuration (includes templates)
.gitlab-ci/
├── templates.yml       # Base templates, caches, services
├── quality.yml         # Quality gates (matches `just precommit`)
├── test.yml            # Parallel test execution
├── deploy.yml          # Canary deployment with auto-rollback
└── README.md           # This file
```

## Unified Workflow

| Local Command | CI Job | Mix Alias |
|---------------|--------|-----------|
| `just precommit` | `quality:check` | `mix check.precommit` |
| `just ci` | `quality:ci` | `mix check.ci` |
| `just test` | `test:*` | `mix test` |

## Pipeline Stages

1. **quality** - Fast-fail quality checks
   - `quality:check` - Format, compile, credo, test (same as `just precommit`)
   - `quality:ci` - Full CI checks (same as `just ci`)
   - `quality:dialyzer` - Type checking (optional)

2. **test** - Parallel test execution
   - `test:unit:1-4` - 4-way parallel unit tests
   - `test:integration` - Integration tests
   - `test:contract` - Contract tests
   - `test:stale` - Changed files only (MR only)

3. **build** - Docker image build

4. **deploy** - Fly.io deployment
   - `deploy:canary` - Canary deployment
   - `deploy:production` - Full promotion after health checks
   - `deploy:rollback` - Auto-rollback on failure

## Templates

### Base Templates (`templates.yml`)

- `.elixir_base` - Standard Elixir job setup
- `.cache_deps` - Dependency caching
- `.cache_plt` - Dialyzer PLT caching
- `.services_database` - PostgreSQL + Meilisearch

### Rule Templates

- `.rules_mr_and_main` - Run on MR and default branch
- `.rules_main_only` - Run only on default branch
- `.rules_schedule` - Run on schedule only

## Usage

### Extending Templates

```yaml
my_job:
  extends:
    - .elixir_base
    - .cache_deps
    - .rules_mr_and_main
  script:
    - mix my_command
```

### Adding a New Quality Check

1. Add to `.gitlab-ci/quality.yml`
2. Extend from `.elixir_base` and appropriate cache
3. Use canonical mix alias if possible

## Backup Files

The original CI configurations are backed up:
- `.gitlab-ci.yml.backup` - Original 1100-line configuration
- `.gitlab-ci-optimized.yml.backup` - Alternative configuration

## Metrics

| Metric | Before | After | Improvement |
|--------|--------|-------|-------------|
| Total Lines | 2023 | 459 | 77% reduction |
| Files | 2 (confusing) | 5 (modular) | Clear structure |
| Duplication | High | Low | Templates reused |

## See Also

- [CLI Cheatsheet](../docs/guides/development/CLI-CHEATSHEET.md) - Local commands
- [.githooks/README.md](../.githooks/README.md) - Git hooks
- [Justfile](../Justfile) - Task runner

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
