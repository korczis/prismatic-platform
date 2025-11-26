# Git Hooks - Prismatic Platform

**Location**: `.githooks/`
**Management**: `just hooks-install`, `just hooks-check`, `just hooks-uninstall`

## Overview

This directory contains git hooks that enforce code quality, security, and consistency standards. All hooks are part of the **ARCHER SUPREME** quality enforcement system.

## Available Hooks

| Hook | Size | Purpose |
|------|------|---------|
| `pre-commit` | 17KB | **Primary** - Full ARCHER SUPREME quality enforcement |
| `pre-commit-performance` | 7KB | Performance-specific checks |
| `pre-commit-privacy` | 1KB | Privacy and security checks |
| `pre-commit-todo-validation` | 4KB | TODO format validation |
| `commit-msg` | 2KB | Commit message format validation |
| `pre-push` | 1KB | Pre-push verification |

## Installation

```bash
# Via Justfile (recommended)
just hooks-install

# Manual installation
mkdir -p .git/hooks
for hook in .githooks/*; do
    ln -sf "../../.githooks/$(basename $hook)" ".git/hooks/$(basename $hook)"
done
```

## Hook Details

### `pre-commit` (Primary)

The main quality gate that runs before every commit. Enforces:

- **Zero Warnings**: Compilation must pass with `--warnings-as-errors`
- **Code Formatting**: All code must be properly formatted
- **Credo Strict**: Static analysis with strict mode
- **Memory Safety**: No `String.to_atom` in web-facing code
- **Timing Patterns**: No `Process.sleep` in production code
- **Guard Functions**: No function calls in guards
- **TODO Format**: All TODOs must have ticket references
- **QDP Prevention**: No new Quality Debt Points
- **Test Suite**: All tests must pass

**Run manually**: `just hooks-run pre-commit` or `./.githooks/pre-commit`

### `commit-msg`

Validates commit message format:

- Must start with capital letter
- Title max 50 characters
- No emojis or ASCII art
- No period at end of title
- Imperative mood (Add, Fix, Update)

**Examples**:
```
✅ Add user authentication feature
✅ Fix memory leak in data processor
❌ add new feature (lowercase)
❌ 🎉 Add feature (emoji)
```

### `pre-push`

Lightweight verification before push:

- Compilation check
- Format check
- Credo strict
- Test suite

### `pre-commit-performance`

Performance-specific checks:

- N+1 query detection
- Memory allocation patterns
- Process spawn patterns
- Database connection management

### `pre-commit-privacy`

Privacy and security checks:

- Sensitive data exposure
- Credential detection
- PII handling

### `pre-commit-todo-validation`

TODO format enforcement:

- All TODOs must have ticket reference: `# TODO(PLAT-123): Description`
- Priority tags required for critical items
- Age tracking for stale TODOs

## Bypassing Hooks (Emergency Only)

```bash
# Skip pre-commit (use sparingly!)
git commit --no-verify -m "Emergency fix"

# Skip pre-push
git push --no-verify
```

**WARNING**: Bypassing hooks may result in CI failures. Use only in genuine emergencies.

## Troubleshooting

### Hook not running
```bash
# Check if hooks are installed
just hooks-check

# Reinstall hooks
just hooks-install
```

### Hook failing
```bash
# Run hook manually for detailed output
just hooks-run pre-commit

# Or directly
./.githooks/pre-commit
```

### Permission issues
```bash
chmod +x .githooks/*
```

## Integration with Justfile

The Justfile provides convenient commands:

```bash
just hooks-install    # Install all hooks
just hooks-check      # Check installation status
just hooks-uninstall  # Remove hooks
just hooks-run <name> # Run specific hook manually
just archer           # Run full ARCHER SUPREME check
just pre-commit       # Alias for archer
```

## Mycelial Network

Git hooks are part of the mycelial toolchain:

```
┌─────────────┐
│  Justfile   │  ← Orchestrates all tools
└──────┬──────┘
       │
┌──────┴──────┐
│  Git Hooks  │  ← Enforces quality gates
│    (6)      │
└──────┬──────┘
       │
┌──────┴──────┐
│ Mix Tasks   │  ← Provides Elixir functionality
└─────────────┘
```

## Related Documentation

- [CLAUDE.md](/CLAUDE.md) - Platform documentation
- [Quality Gates](/.claude/docs/QUALITY_GATES.md) - Quality gate details
- [Justfile](/Justfile) - Task orchestration

---

**ARCHER SUPREME Edition** - Professional Quality Enforcement
