# Git Hooks - Prismatic Platform

**Location**: `.githooks/`
**Version**: 7.0 (Bulletproof Quality Enforcement)
**Last Updated**: 2025-12-06

## Overview

Git hooks enforce **BULLETPROOF QUALITY** through a two-tier enforcement system:

1. **Pre-commit**: Fast checks that catch obvious issues
2. **Pre-push**: Full quality gates that ensure nothing broken reaches remote

## Quick Start

```bash
# Install hooks (one-time, after cloning)
./scripts/setup-quality-enforcement.sh

# Or manually:
git config core.hooksPath .githooks
chmod +x .githooks/*
```

## Enforcement Tiers

### Tier 1: Pre-commit (Fast, Non-blocking for warnings)

| Check | Blocking? | Description |
|-------|-----------|-------------|
| Syntax validation | YES | Staged .ex/.exs files must parse |
| Compilation | YES | Code must compile without errors |
| Secret detection | YES | No API keys, passwords, private keys |
| Debug statements | WARNING | IO.inspect, IEx.pry, dbg() |
| QDP summary | INFO | Shows current quality debt |

**Runs in**: ~5-15 seconds

### Tier 2: Pre-push (Full, Blocking)

| Check | Blocking? | Description |
|-------|-----------|-------------|
| Clean compilation | YES | Zero warnings (`--warnings-as-errors`) |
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
1. **Clean compilation**: `mix compile --warnings-as-errors --force`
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
mix compile --warnings-as-errors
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

# Compilation warnings
mix compile --warnings-as-errors --force

# Credo analysis
mix credo --strict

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

## See Also

- [Quality Enforcement Setup](../scripts/setup-quality-enforcement.sh) - Setup script
- [Quality Gates](../apps/prismatic/lib/mix/tasks/quality/gates.ex) - Quality gates implementation
- [CLAUDE.md](../CLAUDE.md) - Platform documentation
