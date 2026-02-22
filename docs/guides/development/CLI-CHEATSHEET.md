# Developer CLI Cheatsheet

**Version**: 2.1.0 (Phase A - Unified Tooling)
**Last Updated**: 2025-11-28

---

## Quick Start

After cloning the repo, run these commands in order:

```bash
just setup      # Install deps, setup DB, install git hooks
just check      # Verify everything compiles
just dev        # Start development server
```

---

## Canonical Commands (Use These!)

These are THE primary commands for the developer workflow. They ensure consistency between local development and CI.

| Command | What it does | When to use | Time |
|---------|-------------|-------------|------|
| `just setup` | Full project setup (deps, DB, hooks) | After cloning | ~2-5min |
| `just check` | Quick compile + format check | While coding | ~30s |
| `just precommit` | Format, compile, credo, tests | Before committing | ~2-3min |
| `just ci` | Full CI-equivalent check | Before merge request | ~5-10min |
| `just strict` | All environments + dialyzer | Release prep | ~10-15min |

### Mix Alias Equivalents

The Justfile wraps these mix aliases:

```bash
# These are equivalent:
just check      ↔  mix check.fast
just precommit  ↔  mix check.precommit
just ci         ↔  mix check.ci
just strict     ↔  mix check.strict
just setup      ↔  mix dev.setup
```

---

## Development Workflow

### Starting Work

```bash
# Pull latest changes
git pull

# Quick check that everything still works
just check
```

### While Coding

```bash
# Quick feedback loop
just check              # Compile + format check (~30s)

# Run specific tests
just t unit             # Unit tests only
just t fast             # Fast tests only
mix test path/to/test   # Specific test file
```

### Before Committing

```bash
# REQUIRED: Run pre-commit checks
just precommit

# Or if using git hooks (recommended):
just hooks-install      # One-time setup
# Then hooks run automatically on git commit
```

### Before Merge Request

```bash
# Full CI-equivalent check
just ci

# Or for maximum confidence:
just strict
```

---

## Testing Commands

```bash
just t                  # All tests with coverage
just t unit             # Unit tests only
just t integration      # Integration tests
just t fast             # Fast tests (no slow tag)
just t e2e              # End-to-end tests

# Mix aliases (more options)
mix test                # All tests
mix test.stale          # Changed files only
mix test.failed         # Retry failed tests
mix test --only tag     # Tests with specific tag
```

---

## Quality Commands

```bash
just lint               # All linters (credo + archer)
just lint credo         # Credo only
just format             # Apply formatting (modifies files)
just audit              # Security audit

# Check without modifying
mix format --check-formatted
mix credo --strict
```

---

## Server Commands

```bash
just dev                # Start Phoenix server
just serve              # Same as above
just serve 4001         # Custom port
just serve-iex          # With IEx console
```

---

## Git Hooks

```bash
just hooks-install      # Install git hooks (one-time)
just hooks-check        # Check which hooks are installed
just hooks-uninstall    # Remove git hooks
just hooks-run pre-commit  # Run hook manually
```

---

## Troubleshooting

### Compilation Errors

```bash
# Clean build and retry
just clean
just check
```

### Format Issues

```bash
# Apply formatting
just format

# Then check again
just check
```

### Test Failures

```bash
# Run failing tests with more info
mix test --failed --trace

# Run specific test
mix test path/to/test.exs:42
```

### CI Fails but Local Works

```bash
# Run exact CI check locally
just ci

# Or more strict
just strict

# Check in test environment
MIX_ENV=test mix compile --warnings-as-errors
```

---

## Quick Reference Card

```
┌─────────────────────────────────────────────────────────────┐
│  PRISMATIC PLATFORM - DEVELOPER WORKFLOW                   │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  AFTER CLONING:                                             │
│    just setup                                               │
│                                                             │
│  WHILE CODING:                                              │
│    just check          # Quick feedback (~30s)              │
│    just t              # Run tests                          │
│    just dev            # Start server                       │
│                                                             │
│  BEFORE COMMITTING:                                         │
│    just precommit      # Format + compile + credo + tests   │
│                                                             │
│  BEFORE MERGE REQUEST:                                      │
│    just ci             # Full CI check                      │
│                                                             │
│  HELP:                                                      │
│    just                # Show status                        │
│    just help           # Show all commands                  │
│    just discover       # Show all tools                     │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## See Also

- [CLAUDE.md](../../../CLAUDE.md) - Platform documentation
- [Justfile](../../../Justfile) - Complete task runner
- [mix.exs](../../../mix.exs) - Mix aliases
- [.githooks/](../../../.githooks/) - Git hook implementations

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
