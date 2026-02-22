# Tooling and CI/CD Overview

**Prismatic Platform - Complete Developer Workflow Guide**

This document provides a unified overview of local development tooling, git hooks, GitLab CI/CD, and GitHub Actions.

---

## Quick Start

```bash
# 1. Clone and setup
git clone git@gitlab.com:korczis/prismatic-platform.git
cd prismatic-platform
just setup

# 2. Start development
just serve          # Start Phoenix server

# 3. Before committing
just precommit      # Run quality checks

# 4. Before opening MR
just ci             # Full CI-equivalent locally
```

---

## Command Hierarchy

The platform uses a **single source of truth** principle:

```
┌─────────────────────────────────────────────────────────┐
│                    mix.exs aliases                       │
│              (Canonical source of truth)                 │
└────────────────────────┬────────────────────────────────┘
                         │
         ┌───────────────┼───────────────┐
         ▼               ▼               ▼
    ┌─────────┐    ┌──────────┐    ┌──────────┐
    │Justfile │    │Git Hooks │    │GitLab CI │
    │ (local) │    │ (local)  │    │ (remote) │
    └─────────┘    └──────────┘    └──────────┘
```

**All tools run the same canonical commands. No divergence.**

---

## Local CLI (Justfile + Mix)

### Essential Commands

| Command | Time | Description |
|---------|------|-------------|
| `just setup` | ~2min | Initial project setup |
| `just check` | ~30s | Quick feedback while coding |
| `just precommit` | ~2-3min | Pre-commit checks |
| `just ci` | ~5-10min | Full CI-equivalent locally |
| `just strict` | ~10-15min | Strict checks + dialyzer |

### Testing Commands

| Command | Description |
|---------|-------------|
| `just test-fast` | Quick tests (exclude slow) |
| `just test-all` | Full suite with coverage |
| `just t unit` | Unit tests only |
| `just t integration` | Integration tests |

### Utility Commands

| Command | Description |
|---------|-------------|
| `just serve` | Start dev server |
| `just format` | Auto-format code |
| `just format-check` | Check formatting (read-only) |
| `just clean` | Deep cleanup |
| `just doctor` | Health diagnostics |

### Command Equivalence

```
just precommit  =  mix check.precommit  =  .githooks/pre-commit
just ci         =  mix check.ci         =  GitLab quality:ci
```

---

## Git Hooks

Git hooks are installed automatically with `just setup` and enforce quality before commits/pushes.

### Installed Hooks

| Hook | Runs | Purpose |
|------|------|---------|
| `pre-commit` | `mix check.precommit` | Block commits with quality issues |
| `pre-push` | `mix check.ci` | Block pushes with CI-failing code |

### Manual Installation

```bash
just hooks-install
```

### Check Status

```bash
just hooks-check
```

### Bypass (Emergency Only)

```bash
git commit --no-verify
git push --no-verify
```

---

## GitLab CI/CD (Primary)

**GitLab CI is the primary, canonical CI/CD system.**

### Pipeline Architecture

```
.gitlab-ci.yml                 # Main entry point
├── .gitlab-ci/templates.yml   # Reusable templates
├── .gitlab-ci/quality.yml     # Quality gates
├── .gitlab-ci/test.yml        # Parallel tests
└── .gitlab-ci/deploy.yml      # Deployment
```

### Stages

```
quality  →  test  →  build  →  deploy
```

### Key Jobs

| Job | Stage | Command | When |
|-----|-------|---------|------|
| `quality:check` | quality | `mix check.precommit` | MR + main |
| `quality:ci` | quality | `mix check.ci` | main only |
| `quality:dialyzer` | quality | `mix dialyzer` | MR + main (non-blocking) |
| `test:unit:1-4` | test | `mix test --only unit` | MR + main (4-way parallel) |
| `test:integration` | test | `mix test --only integration` | main + changes |
| `test:contract` | test | `mix test --only contract` | main + changes |
| `build:docker` | build | Docker buildx | main (auto) / MR (manual) |
| `deploy:canary` | deploy | `flyctl deploy` | main (after quality) |
| `deploy:production` | deploy | `flyctl scale` | main (after canary) |
| `deploy:rollback` | deploy | `flyctl rollback` | on failure (auto) |

### What Runs When

**On Merge Request:**
```
quality:check → test:unit:1-4 → test:stale
quality:dialyzer (optional)
```

**On Push to main:**
```
quality:check → test:unit:1-4 → build:docker → deploy:canary → deploy:production
quality:ci    → test:integration
              → test:contract
```

### Required for Merge

- `quality:check` must pass
- `test:unit:*` must pass

---

## GitHub Actions (Secondary)

**GitHub Actions provides supplementary CI for GitHub visibility.**

GitLab CI is canonical; GitHub Actions mirrors key checks.

### Active Workflows

| Workflow | Purpose | Trigger |
|----------|---------|---------|
| **ci.yml** | Main CI (quality + tests) | Push/PR |
| **deploy.yml** | Fly.io deployment | Push to main |
| **security.yml** | Security audit | Push + weekly |
| **aiad.yml** | AIAD ecosystem validation | AIAD changes |
| **rust.yml** | Rust NIF build | Rust changes |
| **pr-automation.yml** | PR labeling/comments | PR events |
| **release-automation.yml** | Release management | Push main + manual |
| **mcp-testing.yml** | MCP smoke tests | MCP changes |

### Deprecated Workflows

Moved to `.github/workflows/deprecated/`:
- `scheduled.yml` - Duplicated security.yml
- `feature-day.yml` - Niche/unused

### GitHub vs GitLab

| Aspect | GitLab CI | GitHub Actions |
|--------|-----------|----------------|
| **Role** | Primary, canonical | Secondary, visibility |
| **Triggers** | All pushes, MRs | Push, PRs, specialized |
| **Deployment** | Full canary pipeline | Mirrors GitLab |
| **Tests** | 4-way parallel | Single run |
| **Dialyzer** | Included | Not included |

---

## Deployment Flow

```
Push to main
     │
     ▼
┌──────────────┐
│ Quality Gate │  format, compile, credo, tests
└──────────────┘
     │ pass
     ▼
┌──────────────┐
│ Docker Build │  Build & push to registry
└──────────────┘
     │
     ▼
┌──────────────┐
│   Canary     │  10% traffic, health checks
└──────────────┘
     │ healthy 5min
     ▼
┌──────────────┐
│ Production   │  Scale to 2 instances
└──────────────┘
     │ failure
     ▼
┌──────────────┐
│  Rollback    │  Auto-restore previous
└──────────────┘
```

### Environments

| Environment | URL | Deploy |
|-------------|-----|--------|
| Production | https://prismatic-prod.fly.dev | Auto on main (after tests pass) |

### Required GitLab CI/CD Variables

To enable Continuous Deployment, add these variables in **Settings → CI/CD → Variables**:

| Variable | Description | Flags |
|----------|-------------|-------|
| `FLY_API_TOKEN` | Fly.io deploy token | Masked, Protected |

**Generate Fly.io token**:
```bash
fly tokens create deploy -x 999999h
```

---

## What Runs Each Check

### `just check` / `mix check.fast` (~30s)
```bash
mix compile
mix format --check-formatted
```

### `just precommit` / `mix check.precommit` (~2-3min)
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --strict
mix test
```

### `just ci` / `mix check.ci` (~5-10min)
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --strict
mix test --cover
mix audit
```

### `just strict` / `mix check.strict` (~10-15min)
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force  # all envs
mix credo --strict
mix dialyzer --quiet
mix test --cover
```

---

## Troubleshooting

### "Pre-commit hook failed"

```bash
# See what failed
just precommit

# Common fixes
mix format                    # Fix formatting
mix compile --force           # See warnings
mix credo --strict            # See Credo issues
mix test                      # See test failures
```

### "Pipeline fails with no jobs"

Check for YAML syntax errors:
```bash
yamllint .gitlab-ci.yml .gitlab-ci/*.yml
```

Or use GitLab CI Lint API.

### "Cannot push - pre-push hook fails"

```bash
# Run CI checks locally
just ci

# Emergency bypass (use sparingly)
git push --no-verify
```

### "Tests pass locally but fail in CI"

1. Check environment differences (PostgreSQL version, services)
2. Run with same env: `MIX_ENV=test mix test`
3. Check for flaky tests with `--seed 0`

---

## Quick Reference Card

```
┌────────────────────────────────────────────────────────┐
│               PRISMATIC WORKFLOW CHEATSHEET            │
├────────────────────────────────────────────────────────┤
│                                                        │
│  SETUP           just setup                            │
│                                                        │
│  DEVELOP         just serve                            │
│                  just check         (quick feedback)   │
│                                                        │
│  COMMIT          just precommit     (before commit)    │
│                  git commit -m "..."                   │
│                                                        │
│  PUSH            just ci            (before push)      │
│                  git push                              │
│                                                        │
│  MERGE           Open MR on GitLab                     │
│                  Wait for quality:check + test:unit    │
│                  Merge when green                      │
│                                                        │
│  DEPLOY          Auto on main → canary → production    │
│                                                        │
├────────────────────────────────────────────────────────┤
│  BYPASS          git commit --no-verify (emergency)    │
│  HOOKS           just hooks-install / just hooks-check │
│  HELP            just --list                           │
└────────────────────────────────────────────────────────┘
```

---

## Related Documentation

- [CLI Cheatsheet](CLI-CHEATSHEET.md) - Detailed command reference
- [GitLab CI Overview](GITLAB-CI-OVERVIEW.md) - GitLab CI details
- [Justfile](../Justfile) - All available just commands
- [mix.exs](../mix.exs) - Canonical mix aliases

---

*Last Updated: 2025-11-29*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
