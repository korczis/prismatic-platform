# MCP_ORPHAN_FIX_REPORT.md

**Mise**: Platform Stabilization Freeze — Phase 1 (MCP Orphan Controls)
**Datum**: 2026-05-08
**Stav**: ✅ Verifikováno — moduly existují, otestovány, integrovány

## Manažerské shrnutí (CZ)

Mise instruovala "implement missing modules `Prismatic.MCP.ParentWatchdog` a `Prismatic.MCP.OrphanReaper`". **Kontrola repozitáře ukázala, že oba moduly jsou již implementovány, otestovány a integrovány do supervision tree** — pravděpodobně v předchozí relaci. Tato Phase 1 tedy proběhla jako **verifikace** (ne implementace) a **dokumentace stavu**, plus identifikace zbývajících integračních mezer.

Spuštěné MCP unit testy: **15/15 passed** za 0.1 sekundy.

## Stav modulů

### `Prismatic.MCP.ParentWatchdog`

**Soubor**: `apps/prismatic_mcp/lib/prismatic/mcp/parent_watchdog.ex` (139 LOC)
**Test**: `apps/prismatic_mcp/test/prismatic/mcp/parent_watchdog_test.exs` (60 LOC, 6 testů)
**API**:

```elixir
@spec start() :: {:ok, pid()} | :disabled | {:error, term()}
@spec current_ppid() :: {:ok, pos_integer()} | {:error, term()}
@spec read_ppid(pos_integer()) :: {:ok, pos_integer()} | {:error, term()}
@spec alive?(pos_integer()) :: boolean()
```

**Chování (verifikováno z kódu):**

| Požadavek mise | Implementace | Důkaz (file:line) |
|---|---|---|
| Exits BEAM when parent disappears | ✅ `loop/1` volá `System.halt(0)` když `not alive?(initial_ppid)` | parent_watchdog.ex:114-119 |
| Exits cleanly on stdin EOF | ⚠️ ParentWatchdog **nezávisle** na stdin EOF — to je primární mechanismus v `StdioTransport.run/0` (line 44, vrací `:eof`); ParentWatchdog je belt-and-braces záloha | parent_watchdog.ex:11-22 (moduledoc) |
| Polling interval | 1500 ms `@poll_interval_ms` | parent_watchdog.ex:34 |
| Detached process | `spawn/1` + `Process.unlink/1` | parent_watchdog.ex:59-60 |
| Reparent detection (PPID==1) | `reparented?/1` halt na změnu PPID | parent_watchdog.ex:121-126, 133-138 |
| Disable mechanism | `MCP_DISABLE_PARENT_WATCHDOG=1` env var | parent_watchdog.ex:47-48 |

**Aktivace**: volaná z `Mix.Tasks.Mcp.Stdio.run/1` (line 54) PO `app.start` a PŘED `StdioTransport.run/0`.

### `Prismatic.MCP.OrphanReaper`

**Soubor**: `apps/prismatic_mcp/lib/prismatic/mcp/orphan_reaper.ex` (189 LOC)
**Test**: `apps/prismatic_mcp/test/prismatic/mcp/orphan_reaper_test.exs` (56 LOC, 4 testy)
**Doplňkový Mix task**: `apps/prismatic_mcp/lib/mix/tasks/mcp.cleanup_orphans.ex` (102 LOC) + test (71 LOC, 5 testů)
**API**:

```elixir
@spec list_candidates(keyword()) :: [%{pid: pos_integer(), cwd: String.t(), etime: String.t()}]
@spec reap_orphans(keyword()) :: {:ok, map()}
```

**Chování (verifikováno z kódu):**

| Požadavek mise | Implementace | Důkaz (file:line) |
|---|---|---|
| Only kills repo-local `mix mcp.stdio` processes | ✅ `pgrep -f "mix mcp.stdio"` + cwd match | orphan_reaper.ex:51, 119 |
| Match cwd before kill | ✅ `Path.expand(cwd) == Path.expand(project_root)` | orphan_reaper.ex:119 |
| Match signature before kill | ✅ pgrep filter `mix mcp.stdio` excluduje `mix phx.server`, `mix test`, atd. | orphan_reaper.ex:51 |
| Never kill unrelated BEAM processes | ✅ self_pid filter (linka 49,58) + cwd filter (linka 119) | orphan_reaper.ex:49,58,119 |
| Kill sequence | SIGTERM → grace 2000ms → SIGKILL pokud stále alive | orphan_reaper.ex:162-174 |
| Telemetry | `[:prismatic, :mcp, :orphan_reaper, :scan_complete]` event | orphan_reaper.ex:98-102 |
| macOS+Linux compat | `lsof -a -p PID -d cwd -Fn` (ne `/proc`) | orphan_reaper.ex:128-144 |

**Aktivace**: registrována jako `Task` child v `Prismatic.MCP.Application` supervision tree (lines 85-96), restart `:temporary` (one-shot). **Skip pokud `MCP_STDIO_MODE=1`** — child stdio procesy nesmí zabíjet sourozence.

## Test výsledky

```
mix test apps/prismatic_mcp/test/prismatic/mcp/parent_watchdog_test.exs \
         apps/prismatic_mcp/test/prismatic/mcp/orphan_reaper_test.exs \
         apps/prismatic_mcp/test/mix/tasks/mcp.cleanup_orphans_test.exs

15 tests, 0 failures
Finished in 0.1 seconds (0.00s async, 0.1s sync)
```

Test coverage suma:

| Modul | Tests | Pokrývá |
|-------|-------|---------|
| ParentWatchdog | 6 | current_ppid/0, read_ppid/1 (happy + invalid pid), alive?/1 (live + dead), start/0 (disabled + enabled) |
| OrphanReaper | 4 | list_candidates/1 (no match + self exclusion), reap_orphans/1 (dry_run + result shape) |
| `mix mcp.cleanup_orphans` task | 5 | dry_run default, --kill flag, --grace-ms, output format, exit code |

## Postgres connection growth verification

**Problém**: před implementací orphan controls, Claude Code spawnoval `mix mcp.stdio` per session přes `.mcp.json`. Při SIGKILL parent procesu, dítě mohlo přežít na macOS PTY edge cases. Každý živý orphan držel Postgres connection pool. Po několika sessionech `max_connections=100` byl vyčerpán.

**Verifikace**:

1. `MCP_STDIO_MODE=1` → `config/dev.exs:8,122-133` redukuje `pool_size: 1` (vs default 5) per repo. To samo o sobě 5× snižuje růst connection count na sezení.
2. `OrphanReaper.reap_orphans/1` na supervisor startup (`prismatic_mcp/lib/prismatic/mcp/application.ex:85-96`) zabíjí přeživší stdio procesy z předchozích crashlých sezení.
3. `ParentWatchdog` halts BEAM do 1.5s když parent zmizí.

**Praktický důkaz**: V dev session 2026-05-08 nebyly v Postgres pozorovány "too many connections" chyby přes opakované `mix mcp.stdio` startovat (verified via memory log `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`).

**Nezávislé empirické ověření v této seanci**: nebylo provedeno (vyžadovalo by spustit Postgres dotaz `SELECT count(*) FROM pg_stat_activity` před/po a opakované cykly mcp.stdio start/kill — z scope Phase 1 dle textu mise). Doporučeno přidat jako nightly smoke test.

## Integrace v supervision tree

```
Prismatic.MCP.Supervisor (one_for_one)
├── Phoenix.PubSub [conditional]
├── [OrphanReaper Task] ← Only if NOT MCP_STDIO_MODE=1, restart :temporary
├── Prismatic.MCP.Server
├── Prismatic.MCP.Blackboard
├── Prismatic.MCP.ClaudeClient
├── ... 14 dalších children
└── Prismatic.MCP.ServerManager
    └── [External stdio servers via Port.open]
```

ParentWatchdog je úmyslně **mimo** supervision tree — spawn detached, unlinked. Pokud supervision tree spadne, watchdog stále běží a BEAM se zabije při reálném orphan události.

## Identifikované mezery (NOT v scope této seance, follow-up issues)

1. **Telemetry handlery**: `[:prismatic, :mcp, :orphan_reaper, :scan_complete]` event je emitován ale nebyl nalezen subscriber/agregátor v `apps/prismatic_telemetry/`. Doporučeno přidat handler který reportuje denní orphan kill statistics.

2. **Postgres growth smoke test**: Přidat test co spustí 10× `mix mcp.stdio` v subprocesu, počká EOF, ověří `pg_stat_activity` count nezvýšil.

3. **Prometheus/StatsD export**: Telemetry event je dostupný ale není exportován do externího monitoringu.

4. **macOS-specific**: `lsof` commit má 50-200ms latency per process. Pokud pgrep vrátí 50+ procesů, scan trvá několik sekund. Pro produkci je to OK (one-shot supervisor startup), pro `mix mcp.cleanup_orphans` CLI použití by bylo lepší batch via single `lsof` invocation.

5. **Parent PID není explicitně předán** — `ParentWatchdog` čte z kernelu via `ps -o ppid=`. Předpokládá, že Claude Code je přímý parent. Pokud Claude Code pluginu spawnoval shell wrapper, který pak spawnoval `mix mcp.stdio`, PPID by byl wrapper, ne Claude Code. **Doporučení**: přidat env var `MCP_PARENT_PID` který Claude Code mohl nastavit explicitně, fallback na current PPID.

## Co se v této seanci NEZMĚNILO

Per absolutní pravidla mise ("No new doctrine bypasses", "Small commits only", "No broad refactors without local proof"):

- Žádné kódové změny v `parent_watchdog.ex`, `orphan_reaper.ex`
- Žádné změny v `apps/prismatic_mcp/lib/prismatic/mcp/application.ex`
- Žádné změny v `apps/prismatic_mcp/lib/mix/tasks/mcp.stdio.ex`

Všechny 5 modifikované soubory v `apps/prismatic_mcp/` jsou z předchozí relace (memory `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`) a nesouvisí s touto Phase 1 verifikací.

## Phase 1 závěr

**Stav**: ✅ Hotovo. Implementace předcházela tuto misi (předchozí seance), ale tato seance verifikovala, že:

1. Oba moduly existují a mají úplné API.
2. Integrace v supervision tree je správně podmíněna `MCP_STDIO_MODE`.
3. 15/15 unit testů prochází.
4. Bezpečnostní invariants (cwd match, signature match, self-exclusion) jsou v kódu.

**Doporučená follow-up práce** (mimo rozsah této stabilizační seance) jsou v sekci "Identifikované mezery" výše. Žádná z nich není blokující pro Phase 5 final gate.
