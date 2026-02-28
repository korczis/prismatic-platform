---
name: compile-zero
description: Zero-warning compilation - detect, diagnose, and auto-fix all compilation warnings
argument-hint: [APP-NAME] [--fix] [--force] [--dialyzer]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: dev-workflow
---

## Zero-Warning Compilation for Prismatic Platform

Enforces the platform's absolute zero-warning policy across all 99+ umbrella apps.

## Core Operations

### Full Compilation Check
```bash
# Check all apps for warnings
/compile-zero

# Check specific app
/compile-zero prismatic_web

# Force recompile (clear caches)
/compile-zero --force
```

**Process**:
1. Run `mix compile --warnings-as-errors --force`
2. Parse warning output, categorize by type
3. Report warnings grouped by app and severity
4. Suggest fixes for each warning type

### Auto-Fix Mode
```bash
/compile-zero --fix
```

**Auto-fixable warnings**:
- Unused variables: prefix with `_`
- Unused imports: remove `import` or `alias`
- Missing `@impl true`: add annotation
- Deprecated function calls: update to new API

### Nuclear Cache Fix
```bash
/compile-zero --nuclear
```

When compilation is stuck or producing phantom warnings:
```bash
rm -rf _build/dev/lib/prismatic_claude/ebin
rm -rf priv/plts/dialyzer.plt
mix deps.compile
mix compile --warnings-as-errors --force
```

### Dialyzer Integration
```bash
/compile-zero --dialyzer
```

Runs Dialyzer type analysis after clean compilation:
```bash
mix dialyzer --format dialyxir
```

## Warning Categories

| Category | Priority | Auto-Fix |
|----------|----------|----------|
| Unused variable | Low | Yes - prefix `_` |
| Unused import | Low | Yes - remove |
| Missing @impl | Medium | Yes - add |
| Pattern never matches | High | No - investigate |
| Deprecated call | Medium | Partial |
| Unreachable code | High | No - investigate |

## Key Paths

- **Build artifacts**: `_build/dev/lib/*/`
- **PLT files**: `priv/plts/dialyzer.plt`
- **Mix configs**: `apps/*/mix.exs` (all have `warnings_as_errors: true`)

## Quality Gates

Compilation with zero warnings is enforced by:
- `mix compile --warnings-as-errors` in CI
- Pre-commit hook in `.githooks/pre-commit`
- Quality gates via `mix quality.gates`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
