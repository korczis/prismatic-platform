---
name: credo-sprint
description: Credo strict compliance - priority-based fixing, auto-fix patterns, style enforcement
argument-hint: [APP-NAME] [--fix] [--priority=high|normal|low] [--check=specific-check]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: code-quality
---

## Credo Strict Compliance for Prismatic Platform

Fast Credo analysis with intelligent auto-fixing across the umbrella.

## Core Operations

### Run Credo Analysis
```bash
# Full strict analysis
/credo-sprint

# Single app
/credo-sprint prismatic_web

# High priority only
/credo-sprint --priority=high

# Auto-fix what's possible
/credo-sprint --fix
```

### Priority-Based Fixing
```bash
/credo-sprint --fix --priority=high
```

**Auto-fixable patterns**:
- `Credo.Check.Readability.ModuleDoc` - Add `@moduledoc` stub
- `Credo.Check.Readability.AliasOrder` - Sort aliases alphabetically
- `Credo.Check.Refactor.PipeChainStart` - Restructure pipe chains
- `Credo.Check.Design.AliasUsage` - Replace full module paths with aliases
- `Credo.Check.Consistency.TabsOrSpaces` - Convert to spaces

### Targeted Check
```bash
/credo-sprint --check=Credo.Check.Refactor.CyclomaticComplexity
```

Runs only the specified check and provides detailed fix guidance.

## Key Commands

```bash
mix credo --strict                  # Full strict mode
mix credo --strict --format json    # JSON output for parsing
mix credo apps/prismatic_web/       # Single app
mix credo suggest                   # Suggestions only
mix credo list                      # List all checks
mix credo explain Credo.Check.X     # Explain a check
```

## Credo Categories

| Category | Priority | Count | Focus |
|----------|----------|-------|-------|
| **Consistency** | High | ~10 checks | Tab/space, naming |
| **Readability** | Medium | ~15 checks | Moduledoc, aliases |
| **Refactoring** | Medium | ~12 checks | Complexity, pipes |
| **Design** | Low | ~8 checks | Duplication, tagging |
| **Warning** | High | ~5 checks | Unused, deprecated |

## Key Paths

- **Credo config**: `.credo.exs` (root)
- **Per-app override**: `apps/*/.credo.exs` (if exists)
- **Source files**: `apps/*/lib/**/*.ex`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
