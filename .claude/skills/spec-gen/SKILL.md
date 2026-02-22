---
name: spec-gen
description: Generate @spec typespecs for modules - infer types, validate with Dialyzer, batch generation
argument-hint: <module-or-file> [--all-public] [--validate] [--app=name]
model: claude-sonnet-4-20250514
allowed-tools: Task, Bash, Grep, Glob, Read, Edit, Write
version: 1.0.0
category: code-quality
---

## Typespec Generation for Prismatic Platform

Generates accurate `@spec` annotations by analyzing implementations and usage patterns.

## Core Operations

### Generate Specs for Module
```bash
# Single module
/spec-gen PrismaticPerimeter.SecurityRating

# All public functions in a file
/spec-gen apps/prismatic_core/lib/prismatic_core.ex --all-public

# Entire app
/spec-gen --app=prismatic_perimeter
```

### Generation Process

1. **Parse module** - Extract all public functions and their arities
2. **Analyze implementation** - Infer types from pattern matches, guards, return values
3. **Check existing specs** - Skip functions that already have `@spec`
4. **Cross-reference usage** - Check how functions are called across the codebase
5. **Generate specs** - Write `@spec` annotations above each function
6. **Validate** - Run Dialyzer to confirm specs are correct

### Validation Mode
```bash
/spec-gen --validate --app=prismatic_web
```

Checks existing `@spec` annotations against actual implementations for correctness.

## Type Inference Rules

| Pattern | Inferred Type |
|---------|--------------|
| `def foo(bar) when is_binary(bar)` | `String.t()` |
| `def foo(%User{} = user)` | `User.t()` |
| `{:ok, result}` return | `{:ok, term()}` |
| `{:error, reason}` return | `{:error, term()}` |
| Integer guards | `integer()` or `non_neg_integer()` |
| List operations | `list(term())` |
| Map operations | `map()` or struct type |

## Key Commands

```bash
# Check spec coverage
mix quality.gates  # Includes typespec coverage check

# Dialyzer validation
mix dialyzer --format dialyxir
```

## Key Paths

- **Source files**: `apps/*/lib/**/*.ex`
- **Existing specs**: Search for `@spec` in source files
- **Type definitions**: Search for `@type` in source files

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
