---
name: quality-enforcer
description: Automatic quality enforcement skill - monitors code changes and ensures compliance with 100/100 quality standards
allowed-tools: Read, Edit, Bash, Grep
---

# Quality Enforcer Skill

## When to Use

Automatically activate when:
- Any code file is modified
- Tests need to be run
- Quality metrics are discussed
- Technical debt is mentioned
- Pre-commit checks are needed

## Quality Gates

### Compilation Check
```bash
mix compile --warnings-as-errors --force
```
**Requirement**: Zero warnings

### Credo Analysis
```bash
mix credo --strict
```
**Requirement**: Zero violations

### Dialyzer Type Check
```bash
mix dialyzer
```
**Requirement**: Zero type errors

### Test Coverage
```bash
mix test --cover
```
**Requirement**: All tests passing, coverage > 80%

## 13 Quality Domains

| Domain | Check Command | Standard |
|--------|--------------|----------|
| Dialyzer | `mix dialyzer` | 0 violations |
| Credo | `mix credo --strict` | 0 violations |
| Compilation | `mix compile --warnings-as-errors` | 0 warnings |
| DateTime | Pattern search | Use DateTime.utc_now/1 |
| Guards | Pattern search | Proper guard functions |
| @impl | Pattern search | All callbacks annotated |
| Memory | Pattern search | No leaks |
| Performance | Profile | Optimized patterns |
| Regression | `mix test` | All passing |
| Timing | Pattern search | Use monotonic_time |
| TODO | grep | Tracked items |
| Typespec | Dialyzer | All functions typed |
| Unsafe Map | Pattern search | Safe access only |

## Auto-Remediation

### Unsafe Map Access Fix
```elixir
# Before (violation)
map[:key]

# After (compliant)
Map.get(map, :key)
```

### Missing @impl Fix
```elixir
# Before (violation)
def init(state), do: {:ok, state}

# After (compliant)
@impl GenServer
def init(state), do: {:ok, state}
```

### Timer Fix
```elixir
# Before (violation)
:timer.tc(fn -> work() end)

# After (compliant)
start = System.monotonic_time(:microsecond)
result = work()
elapsed = System.monotonic_time(:microsecond) - start
{elapsed, result}
```

## QDP Calculation

```
QDP = (warnings * 2) + (credo_violations * 1) + (dialyzer_errors * 3) + (test_failures * 5)
```

## Enforcement Protocol

1. **Scan** - Run all quality checks
2. **Calculate** - Compute total QDP
3. **Prioritize** - Highest impact first
4. **Fix** - Apply remediation
5. **Verify** - Re-run checks
6. **Report** - Document results

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
