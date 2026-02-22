---
name: dead-code
description: Dead code detection and safe removal - unused functions, modules, imports, aliases
argument-hint: [APP-NAME] [--remove] [--report] [--type=functions|modules|imports]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: code-quality
---

## Dead Code Detection for Prismatic Platform

Identifies and safely removes dead code across 6,652 .ex files.

## Core Operations

### Full Scan
```bash
# Scan entire codebase
/dead-code

# Scan specific app
/dead-code prismatic_osint_core

# Auto-remove confirmed dead code
/dead-code --remove

# Report only (no changes)
/dead-code --report
```

### Detection Methods

**1. Unused Functions**:
- Private functions never called within their module
- Public functions never called from any module
- Callback implementations for removed behaviours

**2. Unused Modules**:
- Modules never referenced by any other module
- Modules only referenced in removed/dead code

**3. Unused Imports/Aliases**:
- `import` statements where no imported function is used
- `alias` statements where the alias is never referenced

**4. Unreachable Code**:
- Code after unconditional returns
- Pattern match clauses that can never match
- Dead branches in case/cond statements

### Safe Removal Process
```bash
/dead-code --remove --app=prismatic_web
```

**Process**:
1. Identify dead code candidates
2. Cross-reference with all 99 apps (not just current app)
3. Check for dynamic calls (`apply/3`, `String.to_existing_atom/1`)
4. Check for macro-generated references
5. Present candidates with confidence levels
6. Remove only high-confidence dead code
7. Recompile to verify no breakage
8. Run tests to confirm

## Detection Commands

```bash
# Compiler warnings about unused
mix compile --warnings-as-errors --force 2>&1 | grep "unused"

# Find unreferenced modules
mix xref unreachable

# Cross-reference graph
mix xref graph --format dot
```

## Key Paths

- **Source files**: `apps/*/lib/**/*.ex` (6,652 files)
- **Test files**: `apps/*/test/**/*_test.exs` (5,532 files)
- **Cross-ref data**: `mix xref` (built from compilation)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
