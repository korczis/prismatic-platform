# NMSC — Žádná konkurence Mix subprocesů (No Mix Subprocess Contention)

**Verze**: 1.0.0 (CZE bilingual 2026-05-06)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY — Pre-commit hook `.githooks/pre-commit.d/22-nmsc-enforcement` + `mix check.doctrines --pillar nmsc`
**Status**: ACTIVE (AKTIVNÍ)
**Established**: 2026-05-06 (Refs #1628, commits 689116d2f3, 1d559de7e0, 3591bc1e3d)

---

## 🇨🇿 Manažerské shrnutí

NMSC chrání platformu před deadlocky, které vznikají když auto-startovaný GenServer v dev módu spawnuje `mix` subproces přes `System.cmd/2`. Každý takový subproces drží `_build/dev` lock po sekundy až minuty. V kombinaci s `Phoenix.CodeReloader.Server`, který volá `with_build_lock(:infinity)` při každém HTTP requestu, vzniká nekonečný deadlock — celý dev server přestane odpovídat.

V průběhu sezení 2026-05-06 jsme tento anti-pattern zachytili na **3 místech**:

1. **`PrismaticSafety` guardiani** (7 GenServerů spawnujících `mix quality.gates`/`mix compile`/`mix credo`/`mix autoevolve`)
2. **`PrismaticKernel.Health.Monitor`** (spawnuje `mix compile --warnings-as-errors`/`mix test --max-failures 5`/`mix hex.outdated`/`mix hex.audit`/`mix credo --strict`/`mix sobelow`)
3. **`Prismatic.MCP.AutoBootOrchestrator`** (nekonečný retry loop bez limitu)

**Řešení**: gate auto-startup za runtime config flag s defaultem `true` pro produkci a explicit `false` pro `config/dev.exs` + `config/test.exs`. Pattern:

```elixir
defp maybe_start_subprocess_genserver do
  if Application.get_env(:my_app, :feature_enabled, true) do
    [MyApp.SubprocessGenServer]
  else
    Logger.info("[MyApp] SubprocessGenServer disabled via config")
    []
  end
end
```

Subprocesy spouštěné z **on-demand HTTP handlerů** (uživatelem triggerované, nikoliv periodické) jsou OK — označte je markerem `# NMSC:SUBPROCESS_OK` s odůvodněním.

---

## Original English specification

### Purpose

Prevent dev server deadlocks caused by uncontrolled `mix` subprocess spawning from auto-startup GenServers. Phoenix `CodeReloader.Server.with_build_lock/1` uses `GenServer.call(..., :infinity)` — any concurrent process holding `_build/<env>` lock causes every dynamic HTTP request to hang indefinitely.

### Checks

| # | Check | Pattern Detected | Severity |
|---|-------|------------------|----------|
| 1 | **AUTO_STARTUP_MIX_SPAWN** | Module `use GenServer` + `System.cmd("mix", ...)` + no `# NMSC:` marker | BLOCKING |
| 2 | **MISSING_CONFIG_GATE** | Module supervised in `Application.start/2` and spawns `mix` without runtime `Application.get_env` gate | BLOCKING |
| 3 | **INFINITE_RETRY** | GenServer with periodic retry of `mix` subprocess without max-attempts limit | BLOCKING |

### Banned Patterns

```elixir
# ❌ BANNED: GenServer spawns mix unconditionally on startup
defmodule MyApp.QualityWatcher do
  use GenServer

  def start_link(_), do: GenServer.start_link(__MODULE__, nil)

  def init(_) do
    # NMSC violation: spawns mix on every restart, no gate
    {output, _} = System.cmd("mix", ["quality.gates"])
    {:ok, %{output: output}}
  end
end
```

```elixir
# ❌ BANNED: Periodic spawn from handle_info without max-attempts
def handle_info(:tick, state) do
  System.cmd("mix", ["compile"])  # NMSC violation
  Process.send_after(self(), :tick, 30_000)
  {:noreply, state}
end
```

### Required Patterns

```elixir
# ✅ REQUIRED: Config gate on supervisor child
def start(_, _) do
  children = base_children() ++ maybe_quality_watcher()
  Supervisor.start_link(children, strategy: :one_for_one)
end

defp maybe_quality_watcher do
  if Application.get_env(:my_app, :quality_watcher_enabled, true) do
    [MyApp.QualityWatcher]
  else
    Logger.info("[MyApp] QualityWatcher disabled via config")
    []
  end
end
```

```elixir
# ✅ REQUIRED: config/dev.exs + config/test.exs
config :my_app, :quality_watcher_enabled, false
```

```elixir
# ✅ REQUIRED: max_attempts gate on retry loops
@max_recovery_attempts 5

defp handle_failure(server_state) do
  attempts = server_state.attempts + 1
  if attempts >= @max_recovery_attempts do
    {:exhausted, attempts}  # Stop retrying
  else
    {:failed, attempts}
  end
end
```

### Compliance Markers

```elixir
# NMSC:EXEMPT
# - Top of file. Entire module exempt from NMSC checks.
# - Use for: mix tasks (lib/mix/tasks/), test helpers, enforcement
#   infrastructure itself.

# NMSC:SUBPROCESS_OK - <reason>
# - Above the System.cmd("mix", ...) call line, OR as trailing comment.
# - Use for: on-demand HTTP handlers (user-triggered, not periodic),
#   one-shot CLI utilities, properly-isolated Task.Supervisor calls
#   with timeout + error handling.
# - Reason MUST explain why this isn't an auto-startup periodic spawn.
```

### Exemptions (path-based)

The pre-commit hook auto-skips:
- `*_test.exs`, `test/*` — test files
- `lib/mix/tasks/*` — mix tasks ARE mix tasks, not GenServers
- Files containing `# NMSC:EXEMPT` in first 50 lines

The `mix check.doctrines --pillar nmsc` task uses the same exemptions plus `Helpers.exempt?/3`.

### Integration

```bash
# Validate staged files (called automatically by pre-commit)
.githooks/pre-commit.d/22-nmsc-enforcement

# Validate entire repo
mix check.doctrines --pillar nmsc

# Validate specific pillar set including NMSC
mix check.doctrines --pillar nmsc,zero,seal

# Bypass for emergency commit (NOT recommended)
SKIP_NMSC=1 git commit -m "..."
```

### Related Pillars

- **ZERO** (Zero Error Runtime) — NMSC violations cause runtime deadlocks
- **PERF** (Performance Engineering) — NMSC violations cause infinite latency
- **NMND** (No Mercy, No Doubts) — NMSC requires permanent gate, not symptom-patches
- **TACH** (Total Assurance Comprehensive Hardened) — NMSC fixes need regression tests

### Validation Examples

```elixir
# Module that PASSES NMSC
defmodule MyApp.OnDemandPublisher do
  def publish(version) do
    # NMSC:SUBPROCESS_OK - on-demand HTTP handler, user-triggered publish
    {output, 0} = System.cmd("mix", ["hex.publish", version])
    {:ok, output}
  end
end

# Module that PASSES NMSC (gated)
defmodule MyApp.QualityCron do
  use GenServer
  def start_link(_), do: GenServer.start_link(__MODULE__, nil)

  # Module supervised in MyApp.Application only when config flag true
  # (see MyApp.Application.maybe_quality_cron/0 and config/dev.exs)
  def init(_) do
    schedule_check()
    {:ok, %{}}
  end

  def handle_info(:check, state) do
    # NMSC:SUBPROCESS_OK - module is config-gated; only runs when explicit
    {output, _} = System.cmd("mix", ["quality.gates"])
    schedule_check()
    {:noreply, %{state | last: output}}
  end
end

# Module that FAILS NMSC (no marker, no gate)
defmodule MyApp.BrokenWatcher do
  use GenServer

  def init(_) do
    Process.send_after(self(), :scan, 30_000)
    {:ok, %{}}
  end

  def handle_info(:scan, state) do
    # MISSING: # NMSC:SUBPROCESS_OK marker OR config gate
    System.cmd("mix", ["compile"])
    Process.send_after(self(), :scan, 30_000)
    {:noreply, state}
  end
end
```

### History

- **2026-05-06**: Pillar established. Three offenders fixed in commits `689116d2f3` (PrismaticSafety + PrismaticKernel + MCP retry limit) + `1d559de7e0` (resilience patches). Codebase-wide audit found ZERO additional GenServer offenders — pattern is fully established.
- **2026-05-06**: Audit confirmed `apps/prismatic_api/` controllers (SDKPublisher, EvolutionController, QualityController) spawn mix from on-demand HTTP handlers — these are NMSC-OK with explicit markers (commit pending).

---

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement Date**: 2026-05-06
**Doctrine Family**: 21-pillar Prismatic Platform doctrine system
