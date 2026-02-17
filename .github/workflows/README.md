# GitHub Actions - Prismatic Platform

## Overview

GitHub Actions provides supplementary CI/CD for the platform. The primary CI/CD is handled by GitLab CI (see `.gitlab-ci.yml`).

## Unified Developer Workflow

All workflows use the same canonical commands as local development:

| Local Command | GitHub Workflow | Mix Alias |
|---------------|-----------------|-----------|
| `just precommit` | `ci.yml` quality job | `mix check.precommit` |
| `just ci` | `ci.yml` ci-full job | `mix check.ci` |

## Active Workflows

| Workflow | Lines | Trigger | Purpose |
|----------|-------|---------|---------|
| `ci.yml` | 259 | Push, PR | Main CI pipeline (quality + tests) |
| `deploy.yml` | 186 | Push to main | Deployment to Fly.io |
| `security.yml` | 71 | Weekly, main | Security auditing |
| `aiad.yml` | 69 | .aiad/.claude changes | AIAD ecosystem validation |
| `mcp-testing.yml` | 740 | Push, PR | MCP infrastructure tests |
| `pr-automation.yml` | 310 | PR events | PR automation (labels, etc.) |
| `release-automation.yml` | 555 | Tags | Release process |
| `rust.yml` | 61 | Rust changes | Rust component CI |
| `scheduled.yml` | 138 | Cron | Scheduled maintenance |
| `feature-day.yml` | 187 | Manual | Feature flag management |

**Total: 2,576 lines** (down from 5,795 - 55% reduction)

## Workflow Comparison

| Metric | Before | After | Improvement |
|--------|--------|-------|-------------|
| Total Files | 14 | 10 | 29% fewer |
| Total Lines | 5,795 | 2,576 | 55% reduction |
| Duplicated Logic | High | Low | Consolidated |

## Archived Workflows

Old workflows are preserved in `archive/` for reference:

| Old Workflow | Merged Into |
|--------------|-------------|
| `ci.yml` (old) | `ci.yml` (new) |
| `main-ci.yml` | `ci.yml` |
| `quality-gates.yml` | `ci.yml` |
| `deploy-flyio.yml` | `deploy.yml` |
| `deployment.yml` | `deploy.yml` |
| `fly-deploy.yml` | `deploy.yml` |
| `security-audit.yml` | `security.yml` |
| `aiad-validation.yml` | `aiad.yml` |

## Main Workflows

### ci.yml - Main CI Pipeline

The primary CI workflow. Runs on all pushes and pull requests.

**Jobs:**
1. **setup** - Cache dependencies
2. **quality** - Run `mix check.precommit` (format, compile, credo)
3. **test** - Run test suite with PostgreSQL + Meilisearch
4. **ci-full** - Run `mix check.ci` (main/develop only)
5. **summary** - Report results

**Usage:**
```yaml
# Quality job runs same as local
mix check.precommit
```

### deploy.yml - Deployment

Handles deployment to Fly.io with canary strategy.

**Flow:**
1. Build Docker image
2. Deploy to staging
3. Health check
4. Deploy canary to production
5. Monitor canary
6. Promote or rollback

### security.yml - Security Audit

Weekly security scanning.

**Checks:**
- `mix hex.audit`
- `mix deps.audit`
- `mix sobelow`

### aiad.yml - AIAD Validation

Validates the AI-Assisted Development ecosystem when `.aiad/` or `.claude/` changes.

**Checks:**
- AIAD index generation
- Schema validation

## Development

### Testing Workflows Locally

```bash
# Install act (GitHub Actions local runner)
brew install act

# Run CI workflow
act push -j quality

# Run with secrets
act push --secret-file .env.ci
```

### Running Quality Checks Locally

```bash
# Same as ci.yml quality job
just precommit

# Same as ci.yml ci-full job
just ci
```

## Integration with GitLab CI

Both GitLab CI and GitHub Actions run the same commands:

```
┌─────────────────────────────────────────────────────────────┐
│                    UNIFIED CI/CD                            │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│   GitLab CI              GitHub Actions                     │
│   ─────────              ──────────────                     │
│   quality:check       →  ci.yml (quality job)               │
│   test:*              →  ci.yml (test job)                  │
│   deploy:*            →  deploy.yml                         │
│                                                             │
│   Both use:                                                 │
│   • mix check.precommit                                     │
│   • mix check.ci                                            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Secrets Required

| Secret | Required For |
|--------|-------------|
| `GITHUB_TOKEN` | Auto-provided |
| `FLY_API_TOKEN` | deploy.yml |
| `CODECOV_TOKEN` | Coverage upload (optional) |

## See Also

- [.gitlab-ci/README.md](../../.gitlab-ci/README.md) - GitLab CI documentation
- [CLI Cheatsheet](../../docs/guides/development/CLI-CHEATSHEET.md) - Local commands
- [.githooks/README.md](../../.githooks/README.md) - Git hooks
- [Justfile](../../Justfile) - Task runner

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
