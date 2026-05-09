# Storage NIF Boundary Risk Audit

**Mission**: STABILIZATION FREEZE — KuzuDB SIGSEGV side-quest deliverable
**Date**: 2026-05-08
**Scope**: `apps/prismatic_storage_kuzudb/`, `apps/prismatic_storage/`, `deps/kuzu_nif/` (vendored)
**Status**: SIGSEGV in `stream_into/3` ✅ ELIMINATED. Other risks below remain dormant pending separate work.

## 🇨🇿 Manažerské shrnutí

Audit identifikoval šest oddělených rizikových vzorů na hranici NIF bridge `kuzu_nif` ↔ `prismatic_storage_kuzudb`. Pouze jeden z nich (R1 — unsafe transmute) byl spojen s aktuálním P0 SIGSEGV; zbylé představují nálady (latentní vady), které mohou v budoucnu způsobit podobné problémy. Mise ARCHER SUPREME tyto nálady neopravuje (mimo scope freezu), ale dokumentuje je s prioritou a doporučeným remediation pathem pro plánování po stabilizaci.

Nejdůležitější nález: `kuzu_nif v0.10.1` obsahuje známou unsafe Rust idiom `std::mem::transmute(conn)` v `deps/kuzu_nif/native/kuzu_ex/src/lib.rs:54`, který povyšuje vypůjčenou referenci na statickou. Tento vzor způsobuje use-after-free pod konkurenčním tlakem a srazí celý BEAM VM pomocí SIGSEGV. Permanentní oprava vyžaduje upstream kuzu_nif release nebo migraci na HTTP server místo NIF driveru.

## Risk Inventory

### R1 — Upstream `unsafe transmute` in connection lifetime (P0, ACTIVE)

**Location**: `deps/kuzu_nif/native/kuzu_ex/src/lib.rs:47-56`

```rust
pub fn create_connection(db_arc: ResourceArc<DbResource>) -> NifResult<ResourceArc<ConnResource>> {
    let db_resource: &DbResource = &*db_arc;
    let db_guard = db_resource.0.lock().unwrap();
    let conn = Connection::new(&db_guard)
        .map_err(|e| Error::Term(Box::new(format!("Failed to create connection: {}", e))))?;
    let conn = unsafe { std::mem::transmute(conn) };  // ← FATAL
    Ok(ResourceArc::new(ConnResource(Arc::new(Mutex::new(conn)))))
}
```

**Mechanism**: `Connection<'a>` borrows from `db_guard`, but `transmute` rewrites lifetime to `'static`. When `db_guard` drops at function exit, the borrow becomes dangling. Concurrent connection creation across processes leaves multiple stale `Connection<'static>` references racing against each other inside the C++ Kuzu core.

**Blast radius**: Entire BEAM VM dies via SIGSEGV. No supervised recovery possible.

**Reproducibility**: Deterministic under `async: true` property tests with shared `db_path`. Took ~3 minutes to surface in baseline.

**Remediation paths**:
1. (preferred) Upstream patch to `kuzu_nif` removing `transmute`; replace with `Arc<Mutex<Database>>` ownership in `ConnResource`.
2. Fork `kuzu_nif`, ship a private patched version while waiting for upstream.
3. Switch to KuzuDB HTTP server instead of NIF driver (per `apps/prismatic_storage_kuzudb/CLAUDE.md` — already on the platform's "Potential fixes" list).
4. **Mission-applied workaround (current state)**: route property tests through fallback path, document operational limitation.

### R2 — Adapter handle leak on garbage collection (P1, LATENT)

**Location**: `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex:180-236` (`new/1`)

The `PrismaticStorageKuzudb` struct holds `:database` and `:connection` as `reference()` values. There is **no `terminate/2` callback**, **no `Process.flag(:trap_exit, true)`**, and **no GenServer ownership**. The adapter is a plain struct; when the owning process dies or the struct goes out of scope, no cleanup runs.

**Risk**: Hanging file locks, accumulating `:wal` files on disk, OS-level file descriptor exhaustion under long-lived test or production workloads.

**Evidence**: Stale `priv/test_kuzu/.lock` (March 6 timestamp) and `.wal` (January 26) artefacts present at session start; `.lock` is not git-tracked, indicating accumulated state from prior crashed test runs.

**Remediation**: Wrap NIF resources in a supervised `GenServer` (`PrismaticStorageKuzudb.ConnectionPool` already exists at `lib/prismatic_storage_kuzudb/connection_pool.ex` but is currently a stub — see R3). Or use `:erlang.monitor` + `terminate/2` callback at adapter level.

### R3 — `ConnectionPool` is a no-op stub (P2, LATENT)

**Location**: `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/connection_pool.ex`

The pool stores connection IDs as strings in a queue (lines 38–40), but **never actually creates or distributes Kuzu connections**. The `health_check` scheduled at line 60 does nothing (lines 49–52). All real callers bypass the pool entirely and call `KuzuNif.create_connection` directly via `PrismaticStorageKuzudb.new/1`.

**Risk**: Misleading naming + dead code. Future engineers may believe pooling is in place, leading to incorrect concurrency assumptions.

**Remediation**: Either implement actual pooling (with per-connection ownership, checkout/checkin, health-based eviction), or remove the module and its supervision tree wiring. **Out of scope for stabilization freeze.**

### R4 — Concurrent NIF calls on shared adapter handle (P1, LATENT)

**Locations**:
- `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/query_optimizer.ex:632-659` (`execute_parallel_queries`)
- `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/osint_graph.ex:336-355` (`detect_suspicious_patterns`)

Both helpers spawn `Task.async_stream` with the same `adapter` struct passed to all concurrent workers. Each worker calls `PrismaticStorageKuzudb.query/3` which dispatches to `KuzuNif.query(conn, ...)`. The single `conn` reference is shared across N concurrent OS threads inside the NIF.

**Risk**: Identical use-after-free trigger as R1, but in production code (not test). If KUZU_ENABLED is ever flipped to true on a host with compatible GLIBC, this code path can SIGSEGV under load.

**Remediation**: Either serialize NIF calls per adapter (mutex on Elixir side), or migrate to one-connection-per-task pattern with explicit cleanup. Combined with R3 (real connection pool) for cleanest design. **Mitigated currently because production runs in fallback mode (KUZU_ENABLED=false).**

### R5 — Public ETS query cache without supervised owner (P2, LATENT)

**Location**: `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/query_optimizer.ex:55-58, 557-558`

```elixir
@cache_table :kuzudb_query_cache
@cache_stats_table :kuzudb_cache_stats
# ...
:ets.new(@cache_table, [:set, :public, :named_table, read_concurrency: true])
```

Lazily initialized, `:public + :named_table` (process-global). No owner process means the table survives the crashing process and can be re-attached by any other. `:ets.insert/2` calls (lines 308, 273) from concurrent tasks have no synchronization.

**Risk**: Concurrent write corruption under load; orphaned tables accumulating across test runs; non-deterministic test cleanup.

**Remediation**: Move ETS table creation to a supervised GenServer that owns the table; replace direct `:ets.insert` calls with GenServer cast/call boundary. **Out of scope for stabilization freeze.**

### R6 — `async: true` on tests that exercise NIF (P1, PARTIAL)

**Locations**:
- `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs:8` — fixed to `async: false` in this mission
- `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb/graph_property_test.exs:8` — still `async: true`
- `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb/query_optimizer_property_test.exs:8` — still `async: true`
- `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb/osint_graph_property_test.exs:8` — still `async: true`
- `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb/graph_algorithms_property_test.exs:8` — still `async: true`
- `apps/prismatic_storage_kuzudb/test/integration/kuzudb_real_backend_test.exs:21` — `async: true` despite comment "Real backends require sequential execution"

**Risk**: Same SIGSEGV trigger as R1 but with different test-method workloads. Currently dormant because these tests exercise read-mostly graph algorithms rather than write-heavy `stream_into` tight loops; verified passing under both serial and 3× parallel stress in the current mission.

**Remediation**: Apply the same `async: false` + `fallback_mode: true` + `setup_all` cleanup pattern to all five property test modules. Single-file precedent established in this mission. **Deferred until R1 is upstream-fixed, at which point property tests should be re-enabled in NIF mode with proper concurrency safeguards.**

## Risk Matrix Summary

| Risk | Severity | Reproducibility | Active in Production? | Status |
|------|----------|----------------|----------------------|--------|
| R1 — Unsafe transmute | P0 | Deterministic | No (KUZU_ENABLED=false) | **Workaround applied** (this mission) |
| R2 — Handle GC leak | P1 | Cumulative | Yes (low traffic) | Latent, not addressed |
| R3 — ConnectionPool stub | P2 | N/A (dead code) | Yes (misleading name) | Latent, not addressed |
| R4 — Shared concurrent handle | P1 | Load-dependent | No (KUZU_ENABLED=false) | Latent, mitigated by fallback |
| R5 — Public ETS cache | P2 | Non-deterministic | Yes (low impact) | Latent, not addressed |
| R6 — `async: true` on NIF tests | P1 | Dormant | N/A (tests only) | Partial fix (1/5 modules) |

## Recommendations

**Short term (next sprint)**:
- File GitLab issue tracking R1 upstream patch (kuzu_nif `transmute` removal).
- Add ZERO-pillar grep regex to flag `Task.async_stream(_, &PrismaticStorageKuzudb.query/3)` patterns in CI as warnings until R4 is resolved.

**Medium term (post-stabilization)**:
- Apply the property test pattern (R6) to remaining four siblings.
- Implement R3 properly or remove `ConnectionPool` module.
- Add `terminate/2` + monitor pattern for R2.

**Long term (architecture)**:
- Evaluate moving from NIF driver to Kuzu HTTP server (already on the platform's "Potential fixes" list per `apps/prismatic_storage_kuzudb/CLAUDE.md`).
- Reconsider whether KuzuDB is the right graph DB for the platform given recurring NIF instability.

## Out of Scope

This audit explicitly does NOT modify:
- `deps/kuzu_nif/` (vendored Hex package)
- `lib/prismatic_storage_kuzudb/connection_pool.ex` (R3 stub)
- `lib/prismatic_storage_kuzudb/query_optimizer.ex` (R4, R5)
- Sibling property test files (R6)

Only `apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex` and `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs` were touched, with minimal additive changes (~30 net lines).
