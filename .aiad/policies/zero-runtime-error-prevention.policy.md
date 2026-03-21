# ZERO (Zero Error Runtime Operations) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/22-zero-enforcement`
**Status**: ACTIVE

---

## Purpose

Prevent runtime errors through static analysis of code patterns known to cause runtime failures in production Elixir/OTP systems.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **BARE_RESCUE** | `rescue` without specific exception type | Silent error swallowing |
| 2 | **CATCH_EXIT** | `catch :exit` without logging | Process death hidden |
| 3 | **SILENCED_ERROR** | `{:error, _}` without handling | Error path ignored |
| 4 | **PROCESS_EXIT** | `Process.exit/2` with `:kill` | Ungraceful termination |
| 5 | **UNSAFE_ATOM** | `String.to_atom/1` (unbounded) | Atom table exhaustion |
| 6 | **BARE_RAISE** | `raise` with string (not exception) | Unstructured errors |
| 7 | **UNSAFE_BINARY** | `:erlang.binary_to_term` without `:safe` | Arbitrary code execution |
| 8 | **UNSAFE_MAP_DOT** | `map.key` on plain maps in HEEx templates | KeyError crash at render time |

## Banned Pattern: Unsafe Map Dot Access in HEEx (CHECK 8)

**Root Cause**: In HEEx templates, `option.field` on a plain map raises `KeyError` if the key doesn't exist. This is different from assigns (`@field`) which use `Access`. Maps from external sources (e.g., ScenarioEngine, API responses) may not contain all expected keys.

**Banned**:
```elixir
# In HEEx templates - CRASHES if map doesn't have :time_cost key
<%= if option.time_cost do %>
```

**Required**:
```elixir
# Safe access - returns nil for missing keys
<%= if Map.get(option, :time_cost) do %>
```

**Also Banned**: Dot access on consequence/result maps from external modules:
```elixir
# BANNED - field name mismatch causes KeyError
{decision.consequence.brief}           # ScenarioEngine uses :text
{decision.consequence.score_delta}     # ScenarioEngine uses :score_impact

# REQUIRED - fallback chain for field name variants
{Map.get(decision.consequence, :brief) || Map.get(decision.consequence, :text, "")}
```

**When to Apply**: Any time a map comes from a different module (ScenarioEngine, API client, external data), use `Map.get/2` or `Map.get/3` instead of dot access in templates.

## Compliance Markers

```elixir
# ZERO:EXEMPT            - Exempt from all ZERO checks
# ZERO:BARE_RESCUE_OK    - Bare rescue justified (top-level error boundary)
# ZERO:CATCH_EXIT_OK     - Catch :exit justified (graceful shutdown)
# ZERO:SILENCE_OK        - Silenced error justified (expected failure)
# ZERO:PROCESS_EXIT_OK   - Process.exit justified (supervisor strategy)
# ZERO:TO_ATOM_OK        - String.to_atom justified (bounded input)
# ZERO:BARE_RAISE_OK     - String raise justified (simple error)
# ZERO:BINARY_TERM_OK    - binary_to_term justified (trusted source)
```

## Exemptions

- Test files (`*_test.exs`, `test/`)
- Configuration files (`config/`)
- Mix project files (`mix.exs`)
- Migrations
- Enforcement/doctrine files themselves

## Integration

```bash
just validate-zero    # Run ZERO validation
```
