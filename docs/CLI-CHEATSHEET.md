# Developer CLI Cheat Sheet

**Prismatic Platform - Unified Developer Workflow**

This cheat sheet documents the **canonical commands** that work identically across:
- Local development (`just` / `mix`)
- Git hooks (`.githooks/`)
- CI/CD (`.gitlab-ci.yml`)

---

## Quick Start

```bash
# After cloning the repo
just setup

# While coding (quick feedback ~30s)
just check

# Before committing (~2-3min)
just precommit

# Before opening a merge request (~5-10min)
just ci
```

---

## Canonical Commands (5 Essential)

| Command | Time | Description | Mix Equivalent |
|---------|------|-------------|----------------|
| `just setup` | ~2min | Initial project setup | `mix dev.setup` |
| `just check` | ~30s | Quick compile + format check | `mix check.fast` |
| `just precommit` | ~2-3min | Full pre-commit checks | `mix check.precommit` |
| `just ci` | ~5-10min | Full CI-equivalent locally | `mix check.ci` |
| `just strict` | ~10-15min | Strict checks + dialyzer | `mix check.strict` |

---

## Testing Commands

| Command | Description | Mix Equivalent |
|---------|-------------|----------------|
| `just test-fast` | Quick tests (exclude slow) | `mix test --exclude slow` |
| `just test-all` | Full suite with coverage | `mix test.all` |
| `just t unit` | Unit tests only | `mix test --only unit` |
| `just t integration` | Integration tests | `mix test --only integration` |

---

## Command Equivalence Map

```
┌─────────────────┐   ┌────────────────────┐   ┌─────────────────────┐
│    Justfile     │ = │     Mix Alias      │ = │     GitLab CI       │
├─────────────────┤   ├────────────────────┤   ├─────────────────────┤
│ just setup      │ → │ mix dev.setup      │   │ (manual setup)      │
│ just check      │ → │ mix check.fast     │   │ (not in CI)         │
│ just precommit  │ → │ mix check.precommit│ → │ quality:check       │
│ just ci         │ → │ mix check.ci       │ → │ quality:ci          │
│ just test-all   │ → │ mix test.all       │ → │ test:unit:* (4-way) │
└─────────────────┘   └────────────────────┘   └─────────────────────┘
```

---

## What Each Command Runs

### `just check` / `mix check.fast`
```bash
mix compile
mix format --check-formatted
```

### `just precommit` / `mix check.precommit`
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --strict
mix test
```

### `just ci` / `mix check.ci`
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --strict
mix test --cover
mix audit
```

### `just strict` / `mix check.strict`
```bash
mix format --check-formatted
mix compile --warnings-as-errors --force  # all envs: dev, test, prod
mix credo --strict
mix dialyzer --quiet
mix test --cover
```

---

## Git Hooks

Git hooks are automatically installed with `just setup` and call the canonical commands:

| Hook | Runs |
|------|------|
| `pre-commit` | `mix check.precommit` |

**Install manually:**
```bash
just hooks-install
```

**Check status:**
```bash
just hooks-check
```

**Bypass (emergency only):**
```bash
git commit --no-verify
```

---

## Utility Commands

| Command | Description |
|---------|-------------|
| `just dev` | Start development server |
| `just format` | Auto-format code |
| `just format-check` | Check formatting (read-only) |
| `just lint credo` | Run Credo linter |
| `just clean` | Deep cleanup of build artifacts |
| `just doctor` | Health diagnostics |
| `just status` | Toolchain status overview |

---

## Debugging

```bash
# See all available commands
just --list

# Show toolchain status
just status

# Discover all tools
just discover

# Run specific script
just run scripts/dev/launch-multi-claude.sh
```

---

## CI/CD Pipeline Stages

```
quality    →  test        →  build  →  deploy
──────────    ──────────     ─────     ──────
check.pre     unit:1-4       (auto)    staging
check.ci      integration             production
dialyzer      contract
              stale
```

---

## Key Principles

1. **Single Source of Truth**: Mix aliases in `mix.exs` define all commands
2. **Justfile Wraps Mix**: `just` commands call mix aliases
3. **CI Matches Local**: GitLab CI runs the same commands
4. **Hooks Enforce Quality**: Pre-commit blocks bad code
5. **No Divergence**: Local = CI = Hooks = Scripts

---

*Last Updated: 2025-11-29*
*Version: 2.1.0*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
