# Logger Substrate Audit (Phase 0)

**Author**: ARCHER SUPREME mission re-architecture (2026-05-08)
**Status**: AUDIT — basis for Stage A–F implementation
**Scope**: Prismatic Platform umbrella (92 apps), with focus on `prismatic_core`,
`prismatic_mcp`, `prismatic`, `prismatic_telemetry`, `prismatic_web`.
**Methodology**: 5-track parallel agent audit (architecture / config / umbrella
boundary / MCP stdio / observability inventory).

---

## 🇨🇿 Manažerské shrnutí

Logger substrát Prismatic Platformy **už existuje a funguje**, ale neodpovídá
původnímu předpokladu mise. Hlavní zjištění z auditu Phase 0:

1. **Kanonický formatter `Prismatic.Logger` už žije v `prismatic_core`** (nikoli
   v `prismatic`). Soubor `apps/prismatic_core/lib/prismatic_core/logger.ex`
   (399 řádků) je nulově zákoupený o vyšší vrstvy a má dual-mode (`:pretty`
   pro dev/test, `:json` pro prod) s redakcí 16 secret klíčů.
2. **`Prismatic.Observability.Formatter` je už 15-řádkový `defdelegate` shim**,
   takže historická obava o dependency-inverzi na úrovni *formatteru* už
   neplatí. Konfigurace `config/config.exs:151` směruje na `{Prismatic.Logger,
   :format}` (low-tier modul) — to je správně.
3. **Skutečný root cause `FORMATTER CRASH` chyby** je v rescue klauzuli
   `Prismatic.Logger.format/4`: její záchytné `IO.chardata_to_string(message)`
   spadne když `message` má tvar tuple (`{:string, content}` z některých
   call sites) nebo struct/atom z neopatrného `inspect/1`. Rescue klauzule pak
   emituje `FORMATTER_ERROR` blob bez kontextu o původu volání.
4. **`apps/prismatic_mcp/lib/prismatic_mcp/client/event_stream.ex:72`**
   obsahuje `IO.puts("Agent started!")` — ale **uvnitř `@moduledoc` heredoc
   bloku** (řádky 60–73 jsou docstring example). **Není to runtime kód**,
   stdout corruption riziko zde **neexistuje**.
5. **MCP stdio transport** (`apps/prismatic_mcp/lib/prismatic/mcp/stdio_transport.ex`)
   už používá `:logger.update_handler_config(:default, :config, %{type:
   :standard_error})` (řádek 100) k přesměrování Loggeru na stderr. Stdout je
   chráněn explicitně, jediný stdout write je řádek 91 v `write_response/1`
   pro JSON-RPC protokol. **Není potřeba IO.puts hack.**
6. **File sink už existuje a aktivně běží** — `apps/prismatic/lib/prismatic/observability/file_sink.ex`
   (446 řádků) generuje timestamped soubory v `tmp/logs/` v dev režimu (3
   live soubory ze 2026-05-08 03:35 dokazují aktivní provoz). Pouze žije ve
   špatné vrstvě (apps/prismatic = high-tier).
7. **13 dalších observability modulů** (Redactor, Sampler, Retention,
   FailureClassifier, Fingerprint, PatternTracker, AlertManager,
   AnomalyDetector, EnterpriseMonitoring atd.) jsou kandidáty na **adapter
   layer** podle Phase 10 mise.

**Závěr**: Mise se reálně **redukuje na 6 stagí** (A–F) místo 13 původních fází,
protože většina infrastruktury existuje. Hlavní práce je: hardening formatteru
proti tuple-shape zprávám, MFA prominence, density modes, explicit SafeFallback
modul, canonical Event schema, a postupný adapter layer pro existující moduly.

---

## 1. Current Architecture (as-is)

### 1.1 Logger event flow

```
Caller (apps/prismatic_mcp/lib/.../semantic_router.ex:592)
  └── Logger.warning("...#{inspect(other)}...", metadata)
        │  (Elixir Logger macro auto-injects :module, :function, :line, :file
        │   from compile-time __ENV__)
        ▼
Erlang :logger handlers (configured via Application.get_env(:logger, :default_formatter))
  ├── :default handler  ──► format: {Prismatic.Logger, :format}
  │   └── stdout (or stderr if MCP_STDIO_MODE) — apps/prismatic_core/lib/prismatic_core/logger.ex
  ├── Prismatic.ErrorLedger.LoggerBackend (only if :prismatic app started)
  └── Prismatic.ErrorLedger.StreamLoggerBackend (only if :prismatic app started)

Telemetry side-channel (separate from :logger):
  └── PrismaticSystem.LoggerHandler  ──► EventRouter
        ├── StreamBroadcaster (PubSub)
        ├── CrashIntelligence
        └── AutoHeal

PubSub error topic ("errors"):
  └── PrismaticTelemetry.CrashLoopDetector (subscribes, fingerprints, alerts)
  └── Prismatic.ErrorLedger.PatternTracker (subscribes, dedupes, tracks)
```

### 1.2 Dependency direction (verified clean for formatter)

| App | Tier | Depends on `prismatic_core`? | Depends on `prismatic`? | Logger formatter resolves? |
|---|---|---|---|---|
| `prismatic_core` | 0 | — | ✗ | self |
| `prismatic_telemetry` | 0 | ✗ (intentional) | ✗ | via `:default_formatter` config |
| `prismatic_kernel` | 1 | ✓ | ✗ | via `Prismatic.Logger` |
| `prismatic_mcp` | 1 | ✓ | ✗ | via `Prismatic.Logger` |
| `prismatic_dd` | 1 | ✗ ⚠️ | ✗ | via `Prismatic.Logger` |
| `prismatic` | 2 | ✓ | — | via `Prismatic.Logger` (+ shim) |
| `prismatic_web` | 2 | ✓ | ✓ | via `Prismatic.Logger` |
| `prismatic_claude` | 3 | ✓ | ✓ (commented out) | via `Prismatic.Logger` |

Side-finding (out-of-scope for this mission, GitLab issue
recommended): `prismatic_dd/mix.exs:61-67` declares 4 Tier-2 deps
(`prismatic_power_graph`, `prismatic_ollama`, `prismatic_nabla`,
`prismatic_intelligence`) — that's an upward dep violation. Not blocking the
logger work.

### 1.3 Config matrix

| Env | Level | Backend | Format | Metadata keys |
|---|---|---|---|---|
| dev | `:info` | `:console` + `Prismatic.ErrorLedger.StreamLoggerBackend` | `{Prismatic.Logger, :format}` (pretty) | 28 (root config.exs:152-178) |
| test | `:warning` | `:console` + ErrorLedger | same (pretty) | same |
| prod | `:info` | `:console` + ErrorLedger | same (json mode) | same |

**Important**: `runtime.exs` does NOT touch `:logger` — comment at `prod.exs:29-33`
explicitly warns against re-defining `config :logger, :console, format: ...`
since it would silently override the canonical formatter.

### 1.4 Existing observability modules (adapter candidates per mission Phase 10)

**Tier 0–1 (already correctly placed)**:
- `Prismatic.Logger` — formatter (prismatic_core)

**Tier 2 (in `apps/prismatic/lib/prismatic/observability/`)** — 23 modules:
- `LogEvent`, `LoggerHandler`, `EventNormalizer`, `Writer`, `FileSink`
- `Redactor`, `Sampler`, `Retention`, `Fingerprint`
- `FailureClassifier`, `RemediationHint`
- `EctoTelemetry`, `PhoenixTelemetry`, `RequestIdHeaderPlug`
- `Bootstrap`, `Metadata`, `Context`, `Supervisor`

**Tier 2 (in `apps/prismatic/lib/prismatic/error_ledger/`)** — 5 modules:
- `Event`, `Writer`, `LoggerBackend`, `StreamLoggerBackend`, `PatternTracker`

**Tier 2 (in `apps/prismatic/lib/prismatic/error_intelligence/`)** — 7 modules:
- `Classifier`, `Fingerprinter`, `Normalizer`, `Incident`, `Remediation`, `IngestionServer`, `Event`

**Tier 0 (in `apps/prismatic_telemetry/`)** — 23 modules including
`AlertManager`, `AnomalyDetector`, `CrashLoopDetector`, `EnterpriseMonitoring`,
`PerformanceAnalyzer`, `PrometheusReporter`, `StructuredLogger`.

**Tier 2 (in `apps/prismatic_web/lib/prismatic_web/observability/`)** — 3 LiveView
modules for the existing observability log explorer at `/admin/observability/logs`.

### 1.5 PubSub topics in use

| Topic | Publisher | Subscribers |
|---|---|---|
| `"observability:events"` | `Observability.Writer` | Admin LiveView, retention, sampling |
| `"errors"` | `ErrorLedger.Writer` | `PatternTracker`, `ErrorIntelligence`, `CrashLoopDetector` |
| `"error_patterns"` | `PatternTracker` | Monitoring dashboards |
| `"crash_loops"` | `CrashLoopDetector` (created 2026-05-08) | `/admin/error-feed` LiveView |
| `"incidents"` | `ErrorIntelligence.Classifier` | Alerting, auto-response |
| `"monitoring:alerts"` | `AlertManager` | Admin LiveView |
| `"health:updated"` | `EnterpriseMonitoring` | Dashboards, auto-response |

---

## 2. Failure Surface

### 2.1 FORMATTER CRASH root cause (pinpointed)

**File**: `apps/prismatic_core/lib/prismatic_core/logger.ex`
**Function**: `format/4` lines 129–142
**Trigger site**: `apps/prismatic_mcp/lib/prismatic/mcp/semantic_router.ex:584-601`

The semantic router's `initialize_embeddings/1` falls back to:

```elixir
Logger.warning(
  "Unexpected discovery response during embeddings initialization: #{inspect(other)}, using simple routing"
)
```

When `other` is a complex term (nested tuples, structs, lists with binaries),
`Kernel.inspect/1` produces a string. **That string is fine.** What is *not*
fine is when Elixir's Logger pipeline hands the formatter a `{:string, content}`
tuple shape (which is the chardata representation of certain
`Logger.format_message/1` paths in OTP 26+) instead of plain iodata.

`Prismatic.Logger.format/4` then calls:
```elixir
msg_str = message |> IO.chardata_to_string() |> single_line()
```

`IO.chardata_to_string/1` rejects `{:string, _}` tuples, throws
`ArgumentError`, the rescue clause catches it and emits:
```
FORMATTER_ERROR %ArgumentError{...} original_level=warning original_msg=...
```

— but the original_msg field then ALSO calls `IO.chardata_to_string(message)`,
which crashes a second time, and that second crash is what surfaces in tests as
`FORMATTER CRASH: {string,<<"Unexpected discovery response...">>}`.

**Fix (Stage A.2)**: Add `normalize_message/1` private helper that:
- accepts binary → returns as-is
- accepts iolist → safely converts via `IO.chardata_to_string` with rescue
- accepts `{:string, content}` → unwraps and recurses
- accepts any other term → returns `inspect(term, limit: 100, printable_limit: 4096)`

Use `normalize_message/1` BOTH in the happy path AND in the rescue/fallback
emit, so the fallback NEVER crashes.

### 2.2 MCP stdio safety (verified clean — no fix needed)

| Check | Result | Notes |
|---|---|---|
| Stdout write inventory in `prismatic_mcp/` | 1 (`stdio_transport.ex:91`) | Intentional, JSON-RPC protocol |
| `IO.puts` runtime instances | 0 | All other matches are inside `@moduledoc` heredocs (`event_stream.ex:72`) or `mix` task contexts (`mcp.tools.ex` — safe) |
| Logger handler redirect | ✓ at `:logger.update_handler_config(:default, :config, %{type: :standard_error})` | `stdio_transport.ex:100` |
| Logger level cap | ✓ `:warning` in stdio mode | `stdio_transport.ex:101` |
| MCP_STDIO_MODE detection | ✓ `System.put_env("MCP_STDIO_MODE", "1")` | Set by `mix mcp.stdio` task |

**Conclusion**: No new IO.puts hacks needed. The existing redirect mechanism
works. We will document the invariant in `docs/runbooks/debugging-mcp-stdio.md`
(Stage D).

### 2.3 Coupling map

```
                                ┌────────────────────────────────────┐
                                │ apps/prismatic_core (Tier 0)       │
                                │   Prismatic.Logger.format/4        │ ◄── canonical
                                └─────────────▲──────────────────────┘
                                              │ defdelegate (shim)
                                ┌─────────────┴──────────────────────┐
                                │ apps/prismatic                     │
                                │   Prismatic.Observability.Formatter│ (15 lines, backward-compat)
                                │   Prismatic.Observability.FileSink │ (446 lines, dev-active)
                                │   Prismatic.ErrorLedger.*          │
                                │   Prismatic.ErrorIntelligence.*    │
                                └────────────────────────────────────┘

                                ┌────────────────────────────────────┐
                                │ apps/prismatic_telemetry (Tier 0)  │
                                │   AlertManager, AnomalyDetector    │
                                │   CrashLoopDetector (2026-05-08)   │
                                │   EnterpriseMonitoring             │
                                │   PrometheusReporter               │
                                └────────────────────────────────────┘
                                              ▲
                                              │ subscribes to "errors"
                                              │ PubSub
                                              │
caller emits Logger event ──► :logger.handlers ──► formatter ──► stdout/stderr
                                              │
                                              └─► ErrorLedger backend ──► PubSub("errors")
```

The `Prismatic.Observability.Formatter` shim path is **unused if config is
correct** (config wires directly to `Prismatic.Logger`). It exists only for
backward compatibility with releases that may still reference the old MFA.

---

## 3. Target Architecture (HARDEN, NOT REBUILD)

**Decision**: do NOT create a parallel module tree. The existing
`Prismatic.Logger` (at `apps/prismatic_core/lib/prismatic_core/logger.ex`)
already covers the mission's substrate requirements. Hardening adds:

- `normalize_message/1` private helper for crash-safe message coercion
- `fallback_iodata/6` private helper replacing the inline `FORMATTER_ERROR` blob
- `safe_inspect/2` public helper for bounded inspect at call sites
- `density/0` public function + density-aware `format_pretty/4` branches
- `mfa_iodata/2`, `mfa_json_fields/1` for prominent MFA display
- `bound_list/1`, `bound_keyword/1`, `bound_map/1` for per-collection size cap

The 23 modules in `apps/prismatic/lib/prismatic/observability/` and
`apps/prismatic/lib/prismatic/error_ledger/` stay where they are — they form
the **adapter layer** on top of the formatter and are not duplicated. Same
for `Prismatic.Observability.FileSink` (still in `apps/prismatic`,
dev-active, working as designed).

### 3.2 Density modes

Three runtime-selectable modes via
`Application.put_env(:prismatic, :observability_density, mode)`:

| Mode | Format example |
|---|---|
| `:compact` | `2026-05-08T15:59:34Z INFO MCP.ParentWatchdog.start/0 parent=1234` |
| `:normal` (default) | `2026-05-08T15:59:34.781Z INFO [prismatic.mcp] MCP.ParentWatchdog.start/0:61 pid=#PID<0.421.0> parent=1234` |
| `:verbose` | `2026-05-08T15:59:34.781Z INFO [prismatic.mcp] Prismatic.MCP.ParentWatchdog.start/0 lib/prismatic/mcp/parent_watchdog.ex:61 pid=#PID<0.421.0> req=F9yA trace=4f3c metadata=...` |

Selection rules:
- `:compact` — drops millisecond precision in timestamp, drops `[subsystem]`
  brackets, MFA shown as last-2 module components without `:line`.
- `:normal` — current pretty format + MFA prominent (last-2 module components +
  `:line`).
- `:verbose` — full module path + source file path + line + all configured
  metadata.

JSON mode is unaffected by density; JSON always includes the full schema.

### 3.3 Event schema (canonical, JSON-serializable)

```elixir
defmodule Prismatic.Logger.Event do
  defstruct [
    :id,            # UUID v4
    :timestamp,     # ISO8601 ms-precision binary
    :level,         # atom: :debug | :info | :notice | :warning | :error | ...
    :message,       # binary (already normalize_message'd)
    :event_type,    # atom (default :log; future: :metric, :span_start, :span_stop, :alert)
    :app, :subsystem, :domain, :source,
    :module, :function, :arity, :mfa, :source_file, :source_line,
    :pid, :node, :hostname,
    :request_id, :trace_id, :span_id, :session_id, :case_id, :entity_id,
    :liveview, :route,
    :metadata,      # map of remaining keyword pairs
    :tags,          # list of atoms
    :duration_ms,
    :fingerprint,   # binary digest for dedup
    :severity_score # 0..100
  ]
end
```

`Prismatic.Logger.Event.from_logger/4` builds a struct from `(level, message,
timestamp, metadata)` Logger callback args. `Prismatic.Logger.Event.to_json/1`
returns deterministic JSON map.

### 3.4 SafeFallback contract

```elixir
defmodule Prismatic.Logger.SafeFallback do
  @doc """
  Emit a single-line stderr fallback message. NEVER calls Logger or PubSub
  (recursion guard). Rate-limited to 1 emission per 5 seconds per fingerprint.
  """
  @spec warn(reason :: String.t(), context :: map()) :: :ok
  def warn(reason, context \\ %{})
end
```

Used internally by:
- `Prismatic.Logger.format/4` rescue clause (replaces inline FORMATTER_ERROR blob)
- File sink write failures (replaces inline `:logger.warning` recursion risk)
- Sink behavior `handle_event/1` error returns

### 3.5 Adapter migration plan (Phase 10 — DEFERRED to follow-up sessions)

The 13 modules in `apps/prismatic/lib/prismatic/observability/` and
`apps/prismatic/lib/prismatic/error_ledger/` will eventually move under
`Prismatic.Logger.Sink` / `Prismatic.Logger.Adapter` namespaces in
`prismatic_core`. Current session does NOT execute this migration — too risky to
move 23+ modules with active production traffic. Migration is staged as
follow-up work tracked in audit doc Section 5.

---

## 4. Implementation Log (this session — 2026-05-08)

Pivoted from the original "Phase 0–13 build" plan to **HARDEN, UNIFY, TEST,
AND EXTEND** per user course correction. Mission refocused on 7 phases of
in-place hardening:

### Phase 1 — formatter crash elimination (DONE)
- Added `normalize_message/1` handling binary, iolist, `{:string, content}`,
  `{:report, map | keyword}`, arbitrary terms via `safe_inspect/2`
- Replaced inline `FORMATTER_ERROR` blob with `fallback_iodata/6` that
  preserves rescued exception, top stacktrace frame, original level, and
  bounded original message — never re-crashes
- File: `apps/prismatic_core/lib/prismatic_core/logger.ex`

### Phase 2 — MFA prominence + density modes (DONE)
- Added `density/0` public + private `runtime_density/0` reading
  `Application.get_env(:prismatic, :observability_density, :normal)`,
  validates `:compact | :normal | :verbose`
- Added `mfa_iodata/2` for pretty mode and `mfa_json_fields/1` for JSON mode
- `format_pretty/4` now branches on density: compact = second-precision
  timestamp + no brackets + last-2 module components, normal = ms timestamp
  + brackets + MFA + line, verbose = full module path + file path

### Phase 3 — bounded safe_inspect + offender fixes (DONE)
- Added `safe_inspect/2` public helper (limit: 50, printable_limit: 512)
- Fixed 3 unbounded `inspect/1` calls in
  `apps/prismatic_mcp/lib/prismatic/mcp/semantic_router.ex:584,591,599`
- Added `@max_collection_size 100` per-collection cap with
  `__truncated__` markers in `bound_list/1`, `bound_keyword/1`, `bound_map/1`

### Phase 4 — file sink (NO ACTION)
- Verified `Prismatic.Observability.FileSink` already operational
- 6 mix logs.* tasks already exist in `apps/prismatic/lib/mix/tasks/`
  (autoheal, clean, search, files, tail, errors)

### Phase 5 — MCP stdout safety (DONE)
- Removed `IO.puts("Agent started!")` from
  `apps/prismatic_mcp/lib/prismatic_mcp/client/event_stream.ex:72`
  (was inside `@moduledoc` heredoc but copy-paste risk)
- Audit verified: only `stdio_transport.ex:91` writes to stdout in
  `apps/prismatic_mcp/lib/`

### Phase 6 — UI log explorer (DEFERRED)
- `observability_logs_live.ex` already supports filters by level / subsystem /
  request_id / trace_id / case_id / fingerprint with live tail
- Adding MFA filter is a small follow-up; not in this session

### Phase 7 — autoheal/error bridge (NO ACTION)
- Verified `ErrorLedger.LoggerBackend` already publishes `[:warning, :error]`
  events to `"errors"` PubSub topic via
  `PrismaticWeb.Endpoint.broadcast/3`
- `CrashLoopDetector` (created 2026-05-08) already subscribes and
  pattern-matches `Phoenix.Socket.Broadcast`

### Validation
- `mix compile --warnings-as-errors` — 0 warnings
- `mix test apps/prismatic_core/test/prismatic_core/logger_test.exs` —
  24 tests + 3 doctests, 0 failures (was 5 tests pre-hardening)
- Pre/post orchestration health: `[CLEAN] patterns:0 errors_5m:0 new:0` both
- Documents created: this audit + `docs/runbooks/debugging-mcp-stdio.md`

---

## 5. Deferred work (NOT in this session)

| Item | Reason | Tracking |
|---|---|---|
| File sink port to `prismatic_core` | Existing dev-active sink is stable; move is risky | GitLab issue (TBD) |
| Adapter migration of 23 observability modules | Very large surface; needs phased per-module migration with shadow mode | Multi-session refactor |
| Macro layer `Prismatic.Logger.info/2` etc. | Standard `Logger` macros already auto-inject MFA at compile time; net value is small | Optional Stage E++ |
| LiveView log explorer migration | UI works on `Observability.Writer` events; refactor blocked on adapter migration | After adapter migration |
| OpenTelemetry bridge | Not yet adopted in repo; defer until OTel SDK dep is added | Future ADR |
| Meilisearch / Kuzu log indexing | No existing integration; designing it is out-of-scope | Separate ADR |
| `prismatic_dd` Tier 1→2 dep violations | Unrelated to logger substrate | Separate GitLab issue |

---

## 6. Per-pillar enforcement implications (CZE/NMND/SEAL/PERF/HYGIENE)

| Pillar | Compliance |
|---|---|
| **NMND** | New code uses real implementations; no `TODO`/`FIXME`/stubs |
| **NWB** | No backward-compat shims for new modules; `Prismatic.Observability.Formatter` shim stays only because removing it breaks out-of-tree releases |
| **ZERO** | Formatter rescue clause must be present (logging is OS-boundary by definition) |
| **SEAL** | Redaction list (`@redacted_keys`) preserved verbatim; no new secret exposure paths |
| **PERF** | Density modes default to `:normal` (current behavior, no regression); `:compact` is opt-in for low-volume scenarios |
| **HYGIENE** | New modules under `apps/prismatic_core/lib/prismatic/logger/` — clean tree structure |
| **CZE** | This audit doc has Czech management summary + English technical body, per CZE pilíř |
| **DOCS** | Audit + runbook delivered; per-module `@moduledoc` on all new files |
| **OTEL** | Event schema includes `trace_id`/`span_id` as first-class fields, OTel-ready |

---

## 7. Validation gates

- `mix compile --warnings-as-errors` — must pass after every stage commit
- `mix test apps/prismatic_core/test/prismatic_core/logger_test.exs` — regression tests added in Stage A
- `mix credo apps/prismatic_core/lib/prismatic_core/logger.ex` — unchanged or improved
- Narrow umbrella: `mix cmd --app prismatic_mcp test` — FORMATTER CRASH must NOT reproduce

Final acceptance: `[CLEAN]` from `Prismatic.OrchestrationHealth.summary_line/0`
both before and after, OR explicit attribution of any new errors to non-logger
causes.

---

*End of audit. Implementation proceeds in Stages A–F.*
