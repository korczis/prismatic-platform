# Git Hooks - Prismatic Platform

**Location**: `.githooks/`
**Version**: 9.0 (15-Pillar Doctrine Enforcement)
**Last Updated**: 2026-03-24

## Overview

Git hooks enforce **15-Pillar Doctrine Quality** (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW) through a three-tier enforcement system:

1. **Pre-commit**: Fast checks that catch obvious issues
2. **Pre-push**: Full quality gates that ensure nothing broken reaches remote
3. **SIX SIGMA**: Comprehensive quality enforcement with audit logging

## Quick Start

```bash
# Install hooks with profile selection (RECOMMENDED)
./scripts/install-git-hooks.sh

# Or install specific profile:
./scripts/install-git-hooks.sh --profile=standard  # Recommended
./scripts/install-git-hooks.sh --profile=minimal   # Core only
./scripts/install-git-hooks.sh --profile=strict    # Full enforcement
./scripts/install-git-hooks.sh --profile=paranoid  # Maximum protection

# List available hooks:
./scripts/install-git-hooks.sh --list

# Check current status:
./scripts/install-git-hooks.sh --status
```

### Profiles

| Profile | Hooks | Description |
|---------|-------|-------------|
| `minimal` | 4 | Core hooks only (fastest commits) |
| `standard` | 7 | Core + security + cascade (recommended) |
| `strict` | 12 | Standard + quality gates + six sigma |
| `paranoid` | 21 | Maximum protection (slowest) |
| `dev` | 11 | Standard + development aids |
| `full` | 38 | All available hooks |

## Enforcement Tiers

### Tier 1: Pre-commit (Fast, Non-blocking for warnings)

| Check | Blocking? | Description |
|-------|-----------|-------------|
| Syntax validation | YES | Staged .ex/.exs files must parse |
| Compilation | YES | Code must compile without errors |
| ShellCheck | WARNING | Shell scripts pass linting |
| Secret detection | YES | No API keys, passwords, private keys |
| Debug statements | WARNING | IO.inspect, IEx.pry, dbg() |
| QDP summary | INFO | Shows current quality debt |

**Runs in**: ~5-15 seconds

### Tier 2: Pre-push (Full, Blocking)

| Check | Blocking? | Description |
|-------|-----------|-------------|
| Clean compilation | YES | Zero warnings in any `apps/*` project (`mix compile.strict`) |
| Test suite | YES | All tests must pass |
| Credo strict | WARNING | Style and consistency issues |
| Quality gates | YES | mix quality.gates must pass |
| Dialyzer | WARNING | Type checking (if configured) |

**Runs in**: ~1-5 minutes (depending on test suite)

## Installation

### Recommended: Setup Script

```bash
./scripts/setup-quality-enforcement.sh
```

This script:
1. Configures git to use `.githooks` directory
2. Makes hooks executable
3. Verifies prerequisites (Elixir, Mix, Git)
4. Runs initial quality validation
5. Creates quality state tracking

### Manual Installation

```bash
# Configure git hooks path
git config core.hooksPath .githooks

# Make hooks executable
chmod +x .githooks/pre-commit .githooks/pre-push .githooks/commit-msg
```

## Bypassing Hooks (EMERGENCY ONLY)

```bash
# Skip pre-commit (NOT RECOMMENDED)
git commit --no-verify -m "Emergency fix"

# Skip pre-push (EXTREMELY NOT RECOMMENDED)
git push --no-verify
```

**WARNING**: Bypassing hooks will likely result in CI failures and broken deployments.

## Available Hooks

| Hook | Purpose | Enforcement Level |
|------|---------|-------------------|
| `pre-commit` | Fast quality checks on staged files | Blocks on errors |
| `pre-commit-shellcheck` | Shell script linting | Blocks on errors |
| `pre-push` | Full quality gates before push | Blocks on any failure |
| `commit-msg` | Validates commit message format | Blocks on bad format |

## Hook Details

### pre-commit (v7.0)

**Phases**:
1. **Syntax validation**: Checks staged Elixir files compile
2. **Compilation check**: Full `mix compile` (errors only)
3. **Security scan**: Detects hardcoded secrets
4. **Debug statement check**: Warns about debug code
5. **QDP summary**: Shows current quality debt

```bash
# Manual run
./.githooks/pre-commit

# Or with staged files
git add somefile.ex
./.githooks/pre-commit
```

### pre-push (v7.0)

**Phases**:
1. **Clean compilation**: `mix compile.strict` (a root `mix compile --warnings-as-errors`
   exits 0 while a child app prints a warning, #2070)
2. **Test suite**: `mix test`
3. **Credo strict**: `mix credo --strict`
4. **Quality gates**: `mix quality.gates`
5. **Dialyzer**: Type checking (optional)

```bash
# Manual run
./.githooks/pre-push origin https://github.com/user/repo.git
```

## Troubleshooting

### Hooks not running

```bash
# Verify hooks path
git config core.hooksPath
# Should output: .githooks

# Reinstall
./scripts/setup-quality-enforcement.sh
```

### Permission denied

```bash
chmod +x .githooks/*
```

### Hook failing - debug

```bash
# Run manually for full output
./.githooks/pre-commit

# Check specific phase
mix compile.strict
mix test
mix credo --strict
mix quality.gates
```

### Pre-push taking too long

The pre-push hook runs the full test suite. For faster iteration:

```bash
# Run specific tests locally
mix test test/path/to/specific_test.exs

# Then push when ready
git push
```

## Quality Commands

```bash
# Full quality check
mix quality.gates

# Compilation warnings (every warning recorded for an apps/* project, also on a warm build)
mix compile.strict

# Credo analysis
mix credo --strict

# Shell script linting
./scripts/shellcheck-lint.sh           # Full lint
./scripts/shellcheck-lint.sh --quick   # Changed files only
./scripts/shellcheck-lint.sh --fix     # Show fix suggestions

# Run tests
mix test

# Quick pre-commit check
./.githooks/pre-commit
```

## Integration with CI/CD

The git hooks enforce the same standards as CI/CD:

```
Local Development          Git Hooks              CI Pipeline
-------------------       -----------            ------------
mix compile               pre-commit             compile job
mix test                  pre-push               test job
mix credo                 (same commands)        credo job
mix quality.gates         (same commands)        quality job
```

This ensures what passes locally will pass in CI.

## Protected Branches

Pre-push hook provides extra warnings when pushing to:
- `main`
- `master`
- `develop`

## AIAD SIX SIGMA Enforcement

### SIX SIGMA Hooks

In addition to the standard hooks, SIX SIGMA provides enhanced enforcement:

| Hook | Purpose | Features |
|------|---------|----------|
| `pre-commit-six-sigma` | Comprehensive pre-commit | Audit logging, security scan |
| `pre-push-six-sigma` | Full SIX SIGMA gates | JSON reports, bypass detection |

### Using SIX SIGMA Hooks

```bash
# Install SIX SIGMA hooks
./scripts/hooks/install.sh

# Verify installation
./scripts/hooks/install.sh --verify
```

### Bypass Policy (EMERGENCY ONLY)

SIX SIGMA provides a controlled bypass mechanism with audit logging:

```bash
# Bypass pre-commit (audit logged)
AIAD_SIX_SIGMA_BYPASS=1 git commit -m "Emergency fix"

# Bypass pre-push (audit logged)
AIAD_SIX_SIGMA_BYPASS=1 git push
```

**Consequences of bypass:**
- All bypasses are logged to `.aiad/audit/bypass.log`
- CI pipeline will FAIL unless user is whitelisted
- Audit trail created for compliance review

### CI Integration

SIX SIGMA hooks integrate with GitLab CI:

```yaml
# .gitlab-ci.yml includes:
include:
  - local: '.gitlab-ci/six-sigma.yml'
```

CI jobs:
- `six-sigma:bypass-check` - Detects bypass markers, blocks if unauthorized
- `six-sigma:quality-gates` - Runs full SIX SIGMA quality checks
- `six-sigma:publish-report` - Publishes JSON/Markdown artifacts
- `six-sigma:audit-archive` - Archives audit logs (90-day retention)

### Whitelist Configuration

To allow specific users to bypass without CI failure:

```yaml
# In GitLab CI/CD Variables
AIAD_BYPASS_WHITELIST: "admin@company.com,emergency@company.com"
```

## See Also

- [SIX SIGMA Audit System](../.aiad/audit/README.md) - Audit logging documentation
- [SIX SIGMA CI](../.gitlab-ci/six-sigma.yml) - GitLab CI integration
- [Hook Installation](../scripts/hooks/install.sh) - Installation script
- [Quality Enforcement Setup](../scripts/setup-quality-enforcement.sh) - Setup script
- [Quality Gates](../apps/prismatic/lib/mix/tasks/quality/gates.ex) - Quality gates implementation
- [CLAUDE.md](../CLAUDE.md) - Platform documentation

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
