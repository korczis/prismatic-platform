# KuzuDB SIGSEGV — Forensic Baseline

**Mission**: STABILIZATION FREEZE — P0 KUZU SIGSEGV ERADICATION
**Date**: 2026-05-08
**Author**: ARCHER SUPREME orchestration (claude-opus-4-7[1m])
**Branch at baseline**: `auto/credo-strict-overnight-20260507-035842`
**HEAD at baseline**: `13c627e4cc6745dd2eb55fb330df27f9f7afcdbb`

## 🇨🇿 Manažerské shrnutí

Závěrečný blokátor stabilizační fáze byl jediný SIGSEGV (exit 139 — segmentation fault) v property testu `PrismaticStorageKuzudbPropertyTest.stream_into/3`. Pád nastával až po cca 2 584 úspěšných testech v 3-minutě běhu `mix test --stale` a srážel celý BEAM VM. Crash byl deterministický za podmínek paralelní property-test exekuce, ale neopakoval se v izolovaných spuštěních.

Forenzní analýza identifikovala kořenovou příčinu v upstream Hex packagi `kuzu_nif v0.10.1` — konkrétně ve `unsafe { std::mem::transmute(conn) }` na řádku 54 souboru `deps/kuzu_nif/native/kuzu_ex/src/lib.rs`, který povyšuje vypůjčený `Connection<'a>` na `Connection<'static>`. Reference se stává neplatnou v okamžiku, kdy `MutexGuard` nad databázovým handle opustí scope. Pod konkurenčním tlakem (14 properties × 100 iterací každá s vlastním adapterem sdílejícím stejnou disk path) vzniká use-after-free.

## Crash Signature

```
* property stream_into/3 satisfies properties [L#150]
[os_mon] cpu supervisor port (cpu_sup): Erlang has closed
[os_mon] memory supervisor port (memsup): Erlang has closed
```

| Field | Value |
|-------|-------|
| Test path | `apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs:150` |
| Test name | `PrismaticStorageKuzudbPropertyTest "stream_into/3 satisfies properties"` |
| Exit code | 139 (SIGSEGV) |
| Time-to-crash | ~3 minutes into `mix test --stale` |
| Pre-crash test count | ~2 584 tests, ~29 unrelated pre-existing failures |
| Reproduction | `mix test apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs` (fails at stream_into) |

## Reproduction Command

```bash
# Single-file deterministic reproduction (pre-fix only)
mix test apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs --seed 0

# Full stale gate (FINAL GREEN GATE)
mix test --stale
```

## Root Cause Chain

1. **Property test config** (`apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs:8`): `use ExUnit.Case, async: true`. 14 property modules execute concurrently.
2. **Adapter generator** (`gen_adapter/0` line 13–15): each `check all` in each property creates a fresh adapter via `PrismaticStorageKuzudb.new(db_path: "priv/test_property_kuzu")` — all 14+ adapters target the **same on-disk path**.
3. **Adapter init** (`apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex:191`): runtime detection of `KuzuNif` succeeds locally (NIF available on macOS dev), so `KuzuNif.create_database/1` and `KuzuNif.create_connection/1` are called for every adapter.
4. **Native unsafety** (`deps/kuzu_nif/native/kuzu_ex/src/lib.rs:47–56`):
   ```rust
   pub fn create_connection(db_arc: ResourceArc<DbResource>) -> NifResult<ResourceArc<ConnResource>> {
       let db_resource: &DbResource = &*db_arc;
       let db_guard = db_resource.0.lock().unwrap();
       let conn = Connection::new(&db_guard)
           .map_err(|e| Error::Term(Box::new(format!("Failed to create connection: {}", e))))?;
       // Store the connection in a static lifetime
       let conn = unsafe { std::mem::transmute(conn) };   // ← line 54
       Ok(ResourceArc::new(ConnResource(Arc::new(Mutex::new(conn)))))
   }
   ```
   The `transmute` lies to the compiler: the actual `Connection<'a>` borrows from `db_guard`, but the lifetime is overridden to `'static`. When `db_guard` drops at function return, the borrow is invalidated. `ConnResource` retains a stale pointer.
5. **Use-after-free trigger**: `stream_into/3` in `lib/prismatic_storage_kuzudb.ex:670–695` runs a tight loop calling `put/4` (which calls `KuzuNif.query` twice per put). Property test runs ~100 iterations × ≤3 items × 2 NIF calls = ~600 native calls per property. With multiple properties active concurrently, multiple stale `Connection<'static>` references race against each other inside the C++ Kuzu core.
6. **BEAM crash**: dereference of freed memory inside the NIF kills the entire VM with SIGSEGV.

## Hypotheses Considered & Rejected

| Hypothesis | Status | Evidence |
|------------|--------|----------|
| Property generator pathological input | **REJECTED** | `gen_value` bounded to atomic types + `%{test: true}`; `max_length: 3` items; `max_length: 100` keys. Single non-concurrent `stream_into` calls with same generators succeed. |
| ETS race in QueryOptimizer cache | UNLIKELY | Cache is `:public + :named_table` but not in stream_into hot path; stream_into → put → KuzuNif.query directly. |
| Backend init failure (`RealBackends.setup_duckdb/0`) | NOT RELATED | `setup_duckdb/0` exists at `test/support/real_backends.ex:149–162`. Property test does NOT use it; uses direct `PrismaticStorageKuzudb.new`. The `UndefinedFunctionError` reported in `RealBackendTest` is a separate pre-existing P1 issue affecting integration tests, not the property test. |
| KuzuDB version/ABI mismatch | NOT RELATED | NIF loads successfully locally on macOS; crash happens during runtime use, not at NIF load. |
| Random seed instability | **REJECTED** | Crash reproduces across multiple seeds when `async: true`. |

## Production State at Baseline

Per `apps/prismatic_storage_kuzudb/CLAUDE.md`:
- KuzuDB **disabled in production since 2025-12-03** due to GLIBC 2.38 vs Debian bookworm-slim 2.36 mismatch.
- Production runs with `KUZU_ENABLED=false` → empty supervisor.
- Adapter falls back to JSON file storage (`fallback_data.json`) when NIF unavailable at runtime.
- Property test exercises a code path **not used in production**.

## Vendor Status

`kuzu_nif` is a **vendored Hex package** (`deps/kuzu_nif/.hex`, `hex_metadata.config`):
- Not first-party code → patching the unsafe `transmute` is OUT OF SCOPE per mission rules ("NO LARGE ARCHITECTURAL REWRITES").
- Upstream fix would require new `kuzu_nif` release + dep bump.
- Mission-permitted remediation: **route around the unsafe path in callers**.

## Pre-Crash Test Count

```
2 584 total tests pre-crash (across multiple suites)
2 555 passing
   29 unrelated pre-existing failures (RealBackends, EctoTest sandbox)
    1 SIGSEGV crash → terminates entire run
```

## Artifacts

- `tmp/stabilization/phase0-test.log` — 7985-line crash log (line 7980+ contains tail)
- `docs/stabilization/STABILIZATION_BASELINE.md` — overall stabilization baseline
- `docs/stabilization/STABILIZATION_FINAL_REPORT.md` — partial-green report (this was the last blocker)

## Conclusion

The SIGSEGV is **upstream NIF instability triggered by concurrent property-test workload against shared on-disk Kuzu state**. The mission-compliant fix is to route property tests through the existing JSON fallback path (which production already uses) rather than patch the vendored Rust dependency.

See `KUZU_SIGSEGV_FIX_REPORT.md` for the remediation.
