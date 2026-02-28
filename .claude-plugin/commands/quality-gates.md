---
description: Comprehensive quality gate enforcement for Elixir/Phoenix projects
---

# /quality-gates Command

**Quality Guardian** - Zero-tolerance quality enforcement achieving 100/100 score.

## Usage

```
/quality-gates [scope] [--options]
```

## Scopes

| Scope | Description |
|-------|-------------|
| `all` | Complete quality check (default) |
| `compile` | Compilation warnings |
| `credo` | Credo static analysis |
| `dialyzer` | Type specification check |
| `tests` | Test suite execution |
| `coverage` | Code coverage analysis |

## Quality Domains (13 PERFECT)

```
✅ Dialyzer        - Type specifications
✅ Credo           - Code consistency
✅ Compilation     - Zero warnings
✅ DateTime        - Precision handling
✅ Guard Functions - Proper guards
✅ @impl Coverage  - Behavior implementations
✅ Memory Safety   - Resource management
✅ Performance     - Optimization patterns
✅ Regression      - Test coverage
✅ Timing Patterns - System.monotonic_time
✅ TODO Management - Tracked items
✅ Typespec        - Function specifications
✅ Unsafe Map      - Safe access patterns
```

## Commands

```bash
# Full quality check
mix quality.gates

# Individual checks
mix compile --warnings-as-errors --force
mix credo --strict
mix dialyzer
mix test --cover
```

## Examples

```
/quality-gates all
/quality-gates compile --fix
/quality-gates credo --scope apps/prismatic_web
/quality-gates dialyzer --cache-invalidate
```

## CASCADE Methodology

Proven patterns for quality debt elimination:
1. **Type Mismatch** - Fix type specification mismatches
2. **Dead Code** - Remove unused functions
3. **Empty Check** - Handle empty pattern matches
4. **Timer Replacement** - Use monotonic time
5. **Nuclear Cache** - Invalidate Dialyzer PLT

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
