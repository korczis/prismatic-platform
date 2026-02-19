# Quality Gates Skill

The Prismatic Platform enforces absolute quality standards. This skill documents the verification workflow required after every change.

## Verification Workflow (MANDATORY after every change)

```bash
# Step 1: Compilation with zero warnings
mix compile --warnings-as-errors --force

# Step 2: Credo static analysis
mix credo --strict

# Step 3: Run tests for affected apps
mix test apps/<app_name>/test/

# Step 4: Full quality gates (when available)
mix quality.gates
```

## Quality Score: 100/100 (PERFECT)

All 13 quality domains must remain at zero violations:

| Domain | Current |
|--------|---------|
| Dialyzer | 0 violations |
| Credo | 0 violations |
| Compilation | 0 violations |
| DateTime Precision | 0 violations |
| Guard Functions | 0 violations |
| @impl Coverage | 0 violations |
| Memory Safety | 0 violations |
| Performance | 0 violations |
| Regression Prevention | 0 violations |
| Timing Patterns | 0 violations |
| TODO Management | 0 violations |
| Typespec Coverage | 0 violations |
| Unsafe Map Access | 0 violations |

## Anti-Patterns to Avoid

- `length(list) > 0` -- use `list != []` or pattern match instead
- `Process.sleep` in production code
- Missing `@spec` on public functions
- Unsafe `map.field` access -- use `Map.get/3` or pattern matching
- Missing `@impl true` on callback implementations

## Regression Test Protocol

Every bug fix MUST include regression tests:

1. BEFORE fixing: identify root cause
2. CREATE regression test that would catch the bug
3. VERIFY test fails with unfixed code
4. APPLY the fix
5. VERIFY test passes with fixed code

## Quick Quality Commands

```bash
# Full quality check
mix quality.gates

# Quick compilation check
mix compile --warnings-as-errors

# Credo for specific file
mix credo apps/prismatic_web/lib/prismatic_web/live/some_live.ex

# Run specific test
mix test apps/prismatic_web/test/prismatic_web/live/some_live_test.exs
```
