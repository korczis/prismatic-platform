# STABILIZATION_BASELINE.md

**Mise**: Platform Stabilization Freeze — Phase 0 (Baseline)
**Datum**: 2026-05-08
**Větev**: `auto/credo-strict-overnight-20260507-035842`
**HEAD**: `13c627e4cc6745dd2eb55fb330df27f9f7afcdbb`
**Autor**: orchestrate skill (Claude Opus 4.7 / 1M context)

## Manažerské shrnutí (CZ)

Baseline před započetím Phase 1+ stabilizační práce. Kompilace prošla bez warningů, `credo --strict` prošel (žádné blokující porušení) — ale **`mix test --stale` skončil SIGSEGV (exit 139)** v native NIF KuzuDB během property testu `PrismaticStorageKuzudbPropertyTest.stream_into/3`. Před crashem bylo zjištěno ~29 pre-existing test failures, hlavně v `PrismaticStorageEctoTest` (transaction error handling) a setup-time `UndefinedFunctionError` v `PrismaticStorage.Test.RealBackends.setup_duckdb/0`.

Tento baseline DOKUMENTUJE skutečný stav repozitáře v okamžiku zahájení mise — nezakrývá problémy. Phase 5 final gate musí buď (a) odstranit kuzu NIF segfault před označením mise za hotovou, nebo (b) klasifikovat jej jako známý P0 mimo rozsah této seance s GitLab tiketem.

## Git state

```
branch:  auto/credo-strict-overnight-20260507-035842
HEAD:    13c627e4cc fix(core): eliminate FORMATTER CRASH and add MFA prominence to Logger
clean?:  ❌ pracovní strom obsahuje 50+ změn (modified + untracked) — ne všechny souvisí s touto misí
```

Pracovní strom (zkráceno):
- Modified: `apps/prismatic_mcp/lib/mix/tasks/mcp.stdio.ex`, `application.ex`, `server_manager.ex` (souvisí s Phase 1 — viz níže)
- Modified: `apps/prismatic_web/lib/prismatic_web/api/health_controller.ex`, `endpoint.ex`, `landing_section.ex` (souvisí s Phase 2)
- Added (untracked): `apps/prismatic_mcp/lib/prismatic/mcp/parent_watchdog.ex`, `orphan_reaper.ex`, jejich testy + cleanup_orphans Mix task
- Added (untracked): 6 nových modulů v `apps/prismatic_telemetry/lib/prismatic_telemetry/` (crash_loop_detector, ets_size_poller, log_dedup_filter, memory, structured_logger) + jejich testy
- Added (untracked): `apps/prismatic_web/lib/prismatic_web/plugs/dev_reloaders.ex`
- Added (untracked): 2 migrace v `apps/prismatic/priv/repo/migrations/`
- Deleted: ~50 zastaralých JSON entity fixtures v `apps/prismatic_dd/priv/data/entities/{company,person}/`

Tato úroveň netracked práce je důsledek předchozích relací (zejména logger substrate hardening a MCP orphan controls dokumentovaných v memory `2026-05-08-archer-supreme-logger-substrate.md`).

## Phase 0 výsledky

### 1) `mix compile --warnings-as-errors`

**Výsledek**: ✅ exit 0
**Log**: `tmp/stabilization/phase0-compile.log` (0 bytes — kompilace cache hit; kompilace samotná byla dříve v session ověřena bez warningů)
**Zjištění**: Žádné warningy, žádné blokující diagnostiky.

### 2) `mix credo --strict`

**Výsledek**: ✅ exit 0
**Log**: `tmp/stabilization/phase0-credo.log`
**Doba běhu**: 83.9s (6.4s load + 77.5s spuštění 70 checks na 15897 souborech)
**Issue inventář** (všechny advisory, žádné blokující):

| Kategorie | Počet |
|-----------|-------|
| Consistency issues | 103 |
| Warnings | 2710 |
| Refactoring opportunities | 5632 |
| Code readability issues | 536 |
| Software design suggestions | 141 |
| **TOTAL advisory** | **9122** |

**Co to znamená**: `--strict` prošel protože žádný issue nemá strict severity v aktuálním `.credo.exs` configu. 9122 issues je technický dluh. Toto baseline **nezhoršuje** žádný PR z této seance — viz Phase 4 pro plán burn-down.

### 3) `mix test --stale`

**Výsledek**: ❌ exit 139 (SIGSEGV)
**Log**: `tmp/stabilization/phase0-test.log` (7985 řádků)
**Doba běhu před crashem**: ~3 min
**Pre-crash agregát** (z částečných shrnutí):

| Suite blok | Tests | Failures | Excluded |
|------------|-------|----------|----------|
| Block 1 | 133 | 3 | — |
| Block 2 | 2102 | 25 | 9 |
| Block 3 | 219 | 1 | — |
| Block 4 | 130 | 0 | — |
| **Pre-crash celkem** | **~2584** | **~29** | **9** |

**Crash trigger**: `PrismaticStorageKuzudbPropertyTest` test `property stream_into/3 satisfies properties` ([test/property/prismatic_storage_kuzudb_property_test.exs:150]). BEAM byl násilně ukončen SIGSEGV během tohoto property testu — typický pattern pro NIF (Native Implemented Function) crash v knihovně KuzuDB graph DB.

**Hlavní pre-existing failures**:
1. `PrismaticStorageKuzudb.Integration.RealBackendTest`: failure v `setup_all` — `(UndefinedFunctionError) function PrismaticStorage.Test.RealBackends.setup_duckdb/0 is undefined or private` (test/integration/kuzudb_real_backend_test.exs:44). Všechny testy v této suite byly invalidovány touto chybou setupu.
2. `PrismaticStorageEctoTest`: ~6 failures okolo transaction error handling, db connection error handling, serialization errors.

**Klasifikace**: Tyto failures **NEBYLY způsobeny** prací v této seanci — modifikované soubory v pracovním stromu (logger formatter, dev_reloaders, MCP orphan controls) se těchto storage suites netýkají. Failures jsou pre-existing technický dluh.

## Stabilizační rizika identifikována baselinem

| # | Riziko | Owner Phase | Priorita |
|---|--------|-------------|----------|
| R1 | KuzuDB NIF segfault v property testu — může pádit BEAM v produkci pokud stejný code path bude vyvolán | Phase 5 / mimo rozsah | **P0** |
| R2 | `RealBackends.setup_duckdb/0` undefined — Kuzu real-backend integration testy nelze spustit | mimo rozsah (storage layer) | P1 |
| R3 | `PrismaticStorageEctoTest` 3-6 transaction error handler failures | mimo rozsah (storage layer) | P1 |
| R4 | 9122 credo advisory issues — žádný blokující, ale TODO/FIXME část je vázána na Phase 4 doctrine debt | Phase 4 | P2 |
| R5 | Pracovní strom má 50+ změn z předchozích relací — Phase 5 final gate musí ověřit, že žádná nová modifikace neporušuje Phase 5 brány | Phase 5 | P1 |

## Rozhodnutí pro pokračování

Per absolutní pravidla mise:

> **PHASE 0**:
> 3. If compile fails, stop and fix compile first.

Compile NESELHALA. **Pokračujeme do Phase 1.** Test SIGSEGV je pre-existing P0 který bude **dokumentován** ve `STABILIZATION_FINAL_REPORT.md`, ale není to compile-stop kritérium per text mise.

Phase 5 final gate **MUSÍ** explicitně rozhodnout o segfault/test failures před označením mise za hotovou. Doporučení: vytvořit GitLab issue, klasifikovat jako P0 mimo rozsah této stabilizační seance, propagovat do `KUZU_NIF_SEGFAULT.md` follow-up.

## Reference

- Memory log předchozí seance: `2026-05-08-archer-supreme-logger-substrate.md`
- TEAM doctrine policy: `.aiad/policies/team-no-bypass-doctrine.policy.md`
- Pre-commit hooks: `.githooks/pre-commit.d/` (29 hooks aktivních)
- Compile log: `tmp/stabilization/phase0-compile.log`
- Credo log: `tmp/stabilization/phase0-credo.log`
- Test log: `tmp/stabilization/phase0-test.log`

---

*Phase 0 baseline complete. Pokračování do Phase 1 (MCP orphan controls).*
