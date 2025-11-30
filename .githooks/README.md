# Git Hooks - Prismatic Platform

**Location**: `.githooks/`
**Management**: `just hooks-install`, `just hooks-check`, `just hooks-uninstall`

## Overview

Git hooks enforce the **Unified Developer Workflow** by running the same canonical commands used throughout the toolchain.

## Quick Start

```bash
# Install hooks (one-time, after cloning)
just hooks-install

# Verify installation
just hooks-check
```

## Available Hooks

| Hook | Command | What it runs | When |
|------|---------|--------------|------|
| `pre-commit` | `mix check.precommit` | format, compile, credo, test | Before each commit |
| `pre-push` | `mix check.ci` | format, compile, credo, test, audit | Before each push |
| `commit-msg` | (validation) | Commit message format check | On commit |

## How It Works

Hooks delegate to canonical mix aliases defined in `mix.exs`:

```
pre-commit  →  mix check.precommit
                └─> format --check-formatted
                └─> compile --warnings-as-errors --force
                └─> credo (reports errors only, not warnings)
                └─> test

pre-push    →  mix check.ci
                └─> format --check-formatted
                └─> compile --warnings-as-errors --force
                └─> credo (reports errors only, not warnings)
                └─> test --cover
                └─> audit

Note: For strict credo checks, use `mix check.strict` manually.
```

This ensures consistency across:
- Local development (`just precommit`)
- Git hooks (automatic)
- CI pipeline (same commands)

## Installation Methods

### Recommended: core.hooksPath (automatic)

```bash
just hooks-install
# Sets: git config core.hooksPath .githooks
```

Benefits:
- No symlinks needed
- Hooks auto-update when you pull changes
- Works for all developers automatically after setup

### Alternative: Manual verification

```bash
git config core.hooksPath .githooks
chmod +x .githooks/*
```

## Bypassing Hooks (Emergency Only)

```bash
# Skip pre-commit
git commit --no-verify -m "Emergency fix"

# Skip pre-push
git push --no-verify
```

**WARNING**: Bypassing hooks may result in CI failures.

## Troubleshooting

### Hooks not running

```bash
# Check installation
just hooks-check

# Reinstall
just hooks-install
```

### Permission denied

```bash
chmod +x .githooks/*
```

### Hook failing

```bash
# Run manually for details
./.githooks/pre-commit

# Or run the underlying command
mix check.precommit
```

## Extended Checks

For additional static analysis beyond the basic checks, use:

```bash
# Static analysis (memory safety, timing patterns, etc.)
mix hygiene.strict

# Full ARCHER SUPREME check
just archer
```

## Integration

```
┌─────────────────────────────────────────────────────────────┐
│                    UNIFIED WORKFLOW                         │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│   Developer        Git Hooks        CI Pipeline             │
│   ─────────        ─────────        ───────────             │
│   just precommit → pre-commit    → GitLab CI                │
│   just ci        → pre-push      → GitHub Actions           │
│                                                             │
│   All use the same canonical commands:                      │
│   • mix check.precommit                                     │
│   • mix check.ci                                            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## See Also

- [CLI Cheatsheet](../docs/guides/development/CLI-CHEATSHEET.md) - Quick command reference
- [Justfile](../Justfile) - Task runner documentation
- [CLAUDE.md](../CLAUDE.md) - Platform documentation
