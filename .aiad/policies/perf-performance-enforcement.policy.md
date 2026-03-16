# PERF (Performance Engineering Runtime Fence) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/24-perf-enforcement`
**Status**: ACTIVE

---

## Purpose

Enforce performance best practices by detecting anti-patterns: N+1 queries, unbounded queries, inefficient string/list operations, and blocking async handlers.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **N+1_QUERY** | Repo call inside Enum iteration | Database overload |
| 2 | **UNBOUNDED_QUERY** | `Repo.all` without limit clause | Memory exhaustion |
| 3 | **STRING_CONCAT_LOOP** | `<>` inside Enum iteration | Binary copying overhead |
| 4 | **LIST_APPEND** | Multiple `++ [` operations | O(n) list traversal |
| 5 | **SYNC_IN_ASYNC** | `GenServer.call` in `handle_info/cast` | Process blocking |
| 6 | **ENUM_COUNT_EMPTY** | `Enum.count == 0` or `> 0` | Full list traversal |

## Compliance Markers

```elixir
# PERF:EXEMPT             - Exempt from all PERF checks
# PERF:N_PLUS_ONE_OK      - Allow Repo in Enum (batch not feasible)
# PERF:UNBOUNDED_OK       - Allow Repo.all without limit (bounded dataset)
# PERF:STRING_CONCAT_OK   - Allow <> in loop (small dataset)
# PERF:LIST_APPEND_OK     - Allow ++ appends (small lists)
# PERF:SYNC_IN_ASYNC_OK   - Allow GenServer.call in async handler
```

## Integration

```bash
just validate-perf    # Run PERF validation
```
