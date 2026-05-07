# Logger & Observability Audit — Prismatic Platform

**Audit Date**: 2026-05-07
**Scope**: 95 umbrella apps · 8 328 zdrojových souborů · 23 273 Logger volání ve 3 620 souborech
**Auditor**: ARCHER SUPREME (4-track parallel investigation)

> 🇨🇿 **Manažerské shrnutí**: Platforma má rozsáhlou observability infrastrukturu (telemetrie, ErrorLedger, PatternTracker, OrchestrationHealth), ale logger samotný je **fragmentovaný a operačně nebezpečný**. Existují kritické konfigurační chyby (chybějící závislost `LoggerFileBackend`, konfliktní `truncate`, opakované přepisy hladin logu napříč soubory), masivní anti-patterny v aplikačním kódu (13 621 případů eager string interpolace, 6 054 nechráněných `inspect/1` volání, ztráta kontextu napříč asynchronními hranicemi), a chybějící propagace `request_id` do LiveView, Ecto, kanálů a pozadí. Tento dokument popisuje současný stav a roadmapu nápravy.

---

## 1. Current Architecture

### 1.1 Configuration Layers

| Layer | File | Role |
|-------|------|------|
| Base | `config/config.exs` (lines 101-118) | StreamLoggerBackend reg, basic console format, `level: :debug` |
| Dev | `config/dev.exs` (lines 32-62) | Rich metadata, ANSI colors, `level: :info`, `truncate: 8192` |
| Prod | `config/prod.exs` (lines 29-39) | Minimal metadata `[:request_id]`, `level: :info`, compile-time purge |
| Test | `config/test.exs` (line 47) | `level: :warning` |
| Test (optimized) | `config/test_optimized.exs` (lines 70-76) | `backends: []` (no logging) |
| Telemetry | `config/telemetry.exs` (lines 12-219) | StructuredLogger console format, prod LoggerFileBackend, env overrides |
| NMND | `config/nmnd_telemetry.exs` | Telemetry events for NMND framework |
| Perf | `config/performance_optimizations.exs:20` | `truncate: 4096` (CONFLICT with dev) |
| Per-app | `apps/sparkline/config/config.exs:109`, `apps/prismatic_perimeter/config/config.exs:37` | App-local overrides |

### 1.2 Backend & Handler Inventory

| Component | File | Status |
|-----------|------|--------|
| Standard Elixir Logger console | (built-in) | Active |
| `Prismatic.ErrorLedger.StreamLoggerBackend` | `apps/prismatic/lib/prismatic/error_ledger/stream_logger_backend.ex` | Active – 500-entry circular buffer + PubSub fanout |
| `Prismatic.ErrorLedger.LoggerBackend` | `apps/prismatic/lib/prismatic/error_ledger/logger_backend.ex` | Active – warning+ → ErrorLedger |
| `Prismatic.Healing.WarningLoggerBackend` | `apps/prismatic/lib/prismatic/healing/warning_logger_backend.ex` | Active in dev |
| `PrismaticTelemetry.StructuredLogger` | `apps/prismatic_telemetry/lib/prismatic_telemetry/structured_logger.ex` | Format function only, no real backend |
| `PrismaticSystem.LoggerHandler` | `apps/prismatic_system/lib/prismatic_system/logger_handler.ex` | Active – routes to EventRouter |
| `LoggerFileBackend` | `config/telemetry.exs:161` | **BROKEN** – referenced but missing from `mix.exs` deps |

### 1.3 Telemetry Inventory

- `:telemetry.execute/3` callsites: **2 586** napříč apps
- `:telemetry.attach[_many]` setupů: **23+** registrací
- 8 web endpointů s `Plug.RequestId` + `Plug.Telemetry` ✅
- `Plug.Logger` chybí ve všech endpointech (jen `prismatic_claude/lib/prismatic_claude/gateway.ex`)
- `OpenTelemetry`: 0 aktivních dep, jen 3 komentáře "compatible"
- LiveDashboard: aktivní s `PrismaticTelemetry.LiveDashboardPage`
- Prometheus: `:9568/metrics` přes `telemetry_metrics_prometheus_core`
- Sentry: stub (`prismatic_api/lib/prismatic_api/errors/error_reporter.ex` — zakomentováno)

### 1.4 Crash & Error Tracking

- **ErrorLedger**: vlastní persistence vrstva (Event/Writer/StreamLoggerBackend/PatternTracker)
- **PatternTracker**: ETS deduplikace (60min sliding window, threshold 3 pro "new")
- **OrchestrationHealth**: pre/post-step health snapshots přes PatternTracker
- **EventRouter**: routing SASL + supervisor + log eventů
- SASL je v `extra_applications`, ale konfigurace je jen v `dev.exs:705-707`

---

## 2. Discovered Issues — Priority Matrix

### 🔴 CRITICAL (deploy-blocking nebo runtime-fatal)

| # | Issue | Location | Risk |
|---|-------|----------|------|
| C1 | `LoggerFileBackend` referenced in prod config but not in deps | `config/telemetry.exs:161` | **Production startup fails** when prod config loaded |
| C2 | Eager string interpolation in 13 621 Logger calls | celá platforma | CPU/GC waste, latency spikes pod debug load |
| C3 | Async context loss — 2 090+ `Task.async`/`spawn` neprochází metadata | celá platforma | Distributed tracing nelze provést |
| C4 | Stacktrace lost in rescue blocks (~50 lokací loguje jen `inspect(e)`) | různá místa | Production debug blackout |
| C5 | Ecto query log není konfigurován — defaultní debug spam nebo nic | všechny repos | Volba mezi noise a slepotou |

### 🟠 HIGH (operational pain, plánovat během sprintu)

| # | Issue | Location | Risk |
|---|-------|----------|------|
| H1 | 6 054 `inspect/1` v Logger zprávách (Plug.Conn, Changeset, full state) | široký scope | OOM risk, log truncation |
| H2 | Truncate konflikt 8192 (dev) vs 4096 (perf) — last-write-wins | dev.exs:59 vs perf:20 | Nondeterministické chování |
| H3 | Logger level dvojitě přepisován v telemetry.exs — `:debug` v dev poté `:info` v dev.exs | telemetry.exs:85 vs dev.exs:56 | Dev runs see debug instead of info |
| H4 | `request_id` se nepropaguje do LiveView mount/handle_event | celý LiveView codebase | Korelace HTTP→LV nemožná |
| H5 | Žádný `Plug.Logger` na endpointech | 8 endpointů | Lidsky čitelný HTTP log chybí |
| H6 | "Loaded 0 OSINT sources" je low-signal warning místo strukturovaného diagnostic | `sources_initializer.ex:223` | Critical bootstrap failure neviditelný |
| H7 | Base config má `metadata: []` — request_id se ztratí, když dev/prod override neaplikuje | config.exs:107-109 | Production safety dependson env override |
| H8 | Žádná propagace `request_id` do Ecto query logů | `repo.ex` × 9 | Slow query → request korelace nemožná |
| H9 | Channel join/leave/handle_in nemají Logger contextové volání | 6+ kanálů | User session blackout |

### 🟡 MEDIUM (technical debt)

| # | Issue | Location | Risk |
|---|-------|----------|------|
| M1 | 44× deprecated `Logger.warn` (Elixir 1.15+) | docs + auto-fixer code | Compiler warnings |
| M2 | ~40 `IO.puts/inspect` v lib kódu (mimo mix tasks) | algorithms, web utilities | Stdout pollution v containers |
| M3 | `format_timestamp` v `StructuredLogger` má microsecond precision ale ne ms-stable ISO8601 | structured_logger.ex:113 | Inconsistent timestamps |
| M4 | LiveView telemetrie `[:phoenix, :live_view, :*]` se neattachuje | platforma | Mount/event metrics chybí |
| M5 | Žádná centrální `Prismatic.Observability` API — každý app loguje svým způsobem | celý codebase | Inconsistent metadata schema |
| M6 | `StructuredLogger.emit/3` volá `Logger.log` s celým JSON payloadem jako message + duplikuje to do metadata | structured_logger.ex:68 | Double-encoding, log size 2× |
| M7 | StreamLoggerBackend max_buffer=500 fixed — pod zátěží 5 sekund logu | config.exs:105 | Lost forensic context |

### 🟢 LOW (cosmetic/nice-to-have)

| # | Issue | Location | Risk |
|---|-------|----------|------|
| L1 | 84 multi-line + 30 string-concat log zpráv | různá místa | Aesthetics; mostly intentional |
| L2 | Žádná OpenTelemetry distribuovaná tracovatelnost | platforma | Future-proofing only |

---

## 3. Risk Assessment

### Production Outage Vectors

1. **Bootstrap failure** (C1): kontejner v prod environment narazí na nenačtený `LoggerFileBackend`, padá hned po `Application.start`. Uniká attention pokud první deploy běžel před přidáním prod fileberzony.
2. **OOM under error storm** (H1): single Plug.Conn obsahuje cookies, full body, asssign mapu — `inspect(conn)` v error logu může mít 50+ KB. 100 souběžných selhání → 5 MB v paměti loggeru → potential GC stall.
3. **CPU degradation under debug** (C2): pokud někdo zapne `:debug` level v prod (lze přes `Logger.configure/1` runtime), 13 621 eager interpolation callsitů začne stavět string i pro suppressed levely. Non-trivial overhead pro hot loops (RealtimeIntelligenceGenerator, OSINT loaders).

### Forensic / Incident Response Vectors

1. **Async failures untracable** (C3): error v `Task.async` ztrácí parent `request_id`. Když dojde k incidentu, nelze říct "tato chyba patří k tomu requestu".
2. **Crash bez stacku** (C4): `rescue e -> Logger.error("Failed: #{inspect(e)}")` zachytí jen `Exception.message/1`-ekvivalent. Stacktrace zmizí, debug nemožný.
3. **Log → request korelace** (H4, H8, H9): event v LiveView, Ecto query nebo channel msg — nelze přiřadit k vstupnímu HTTP requestu.

### Operational Cost Vectors

1. **Log volume explosion** (H1, M6, M7): `inspect(state)` na 1000-element ETS tabulce + JSON re-encoding v StructuredLogger × 100 req/s = ~ 10 GB/h disk write.
2. **Noisy bootstrap** (H6): "Loaded 0 OSINT sources" jako warning v každém boot — operator filtruje a začne ignorovat skutečné warnings.

---

## 4. Missing Capabilities

| Capability | Current | Required |
|------------|---------|----------|
| Single-source-of-truth formatter (dev pretty + prod JSON) | Two formatters částečně překrývají | Jeden modul, env-driven |
| Async metadata propagation helper | Žádný | `Prismatic.Observability.Metadata.task_async/2` |
| ISO8601 millisecond-precise UTC timestamps | Inconsistent (system_time:microsecond + naive_to_iso8601) | Stable formatter contract |
| Plug pipeline with Plug.Logger + request_id response header | Chybí | Standard plug shipped with platform |
| LiveView lifecycle telemetry handler | `:phoenix, :live_view, :*` events neattacheny | Default handler v aplikaci |
| Slow query handler s thresholdem | Default logging nebo nic | `Prismatic.Observability.Ecto` |
| OSINT bootstrap structured diagnostic | Multi-line warning string | Telemetry event + context-rich log |
| Mix DX tasks (`logs.tail`, `logs.errors`) | Žádné | Live tail + ANSI pretty + filter |
| Secret redaction in metadata | Žádný | Configurable redactor v formatteru |
| Per-module log level overrides | Manual | Configurable map ve startup |
| Request_id propagation do Task / Ecto / Channel | Manual / chybí | `with_metadata/2` + helpers |

---

## 5. Recommended Architecture

```
┌────────────────────────────────────────────────────────┐
│         Application code calls Logger.X(...)            │
│         (or PrismaticTelemetry.X for structured)        │
└──────────────────────┬─────────────────────────────────┘
                       ▼
┌────────────────────────────────────────────────────────┐
│  Logger.metadata enriched per-process via               │
│   Prismatic.Observability.Metadata.{put, with, inherit}│
│   → Plug pipeline (request_id, trace_id, user_id)       │
│   → LiveView on_mount hook (session, view, request_id)  │
│   → Task.async helper (parent metadata inheritance)     │
└──────────────────────┬─────────────────────────────────┘
                       ▼
┌────────────────────────────────────────────────────────┐
│     Prismatic.Observability.Formatter (single source)   │
│  ┌──────────────────────┬─────────────────────────────┐ │
│  │  :dev / :test → text │  :prod → JSON line          │ │
│  │  ANSI colored        │  ECS-compatible schema      │ │
│  │  Aligned metadata    │  Stacktrace structured       │ │
│  │  ISO8601 + ms        │  ISO8601 + ms               │ │
│  └──────────────────────┴─────────────────────────────┘ │
└──────────────────────┬─────────────────────────────────┘
                       ▼
┌────────────────────────────────────────────────────────┐
│  Standard `:logger_std_h` → stdout                       │
│  Plus existing backends:                                  │
│   - StreamLoggerBackend (LiveView feed)                   │
│   - ErrorLedger.LoggerBackend (warning+ → persistent)     │
│   - WarningLoggerBackend (dev auto-heal)                  │
└────────────────────────────────────────────────────────┘
```

### 5.1 Canonical Metadata Schema

| Key | Type | Source | Example |
|-----|------|--------|---------|
| `request_id` | binary | `Plug.RequestId` | `"FslW1234..."` |
| `trace_id` | binary | OTel-compatible 16-byte hex | `"a1b2c3..."` |
| `span_id` | binary | OTel-compatible 8-byte hex | `"1234abcd"` |
| `user_id` | integer/binary | Auth hook | `42` |
| `session_id` | binary | Phoenix session | `"abc123"` |
| `view` | atom/binary | LiveView module | `PrismaticWeb.Cases.IndexLive` |
| `node` | atom | `Node.self/0` | `:prismatic@host` |
| `pid` | binary | `inspect(self())` | `"#PID<0.123.0>"` |
| `module`, `function`, `line` | mfa | Logger built-in | — |
| `case_id`, `entity_id`, `tool` | domain | App-specific | DD/OSINT |
| `duration_ms` | integer | telemetry stop event | `42` |
| `app` | atom | umbrella app | `:prismatic_dd` |
| `subsystem` | atom | logical layer | `:storage`, `:llm`, `:osint` |

### 5.2 Formatter Contract

```elixir
@callback format(level :: atom(), message :: iodata(),
                 timestamp :: Logger.Formatter.time(),
                 metadata :: keyword()) :: iodata()
```

**Dev format** (single line, ANSI):
```
2026-05-07T01:42:13.482Z INFO  [prismatic_web.cases] Mounted view req=Fs1W… user=42 view=Index
```

**Prod format** (JSON line):
```json
{"@timestamp":"2026-05-07T01:42:13.482Z","level":"info","msg":"Mounted view","request_id":"FslW...","user_id":42,"view":"Elixir.PrismaticWeb.Cases.IndexLive","node":"prismatic@host","pid":"#PID<0.123.0>","module":"PrismaticWeb.Cases.IndexLive","line":42,"app":"prismatic_web"}
```

---

## 6. Implementation Roadmap

### Phase A — Foundations (this PR, this session)

- [x] Phase 0: Audit document (this file)
- [x] Phase 1+2+3: `Prismatic.Observability` core
  - `Prismatic.Observability.Formatter` (dev pretty + prod JSON, ms-precise UTC)
  - `Prismatic.Observability.Metadata` (canonical keys, async-safe propagation, redaction)
  - `Prismatic.Observability.Defaults` (canonical metadata key list)
- [x] Phase 4: Config consolidation
  - Fix `LoggerFileBackend` deps gap (remove unused config OR add dep)
  - Wire new formatter v `dev.exs` + `prod.exs`
  - Resolve truncate konflikt + level override
- [x] Phase 7: OSINT bootstrap structured diagnostic
- [x] Phase 11: `mix logs.tail` + `mix logs.errors`
- [x] Phase 13: Tests (formatter + metadata + bootstrap)
- [x] Phase 14: Docs (logger-observability.md, logger-metadata.md)

### Phase B — Propagation (next sprint)

- LiveView on_mount hook injecting `request_id` from session
- Plug shipping `Plug.Logger` + response header `x-request-id`
- Ecto `prepare_message/3` injecting request_id into query logs
- Channel `Phoenix.Channel` macro wrapper s loggerem
- Task helper: `Prismatic.Observability.Metadata.task_async/2`

### Phase C — Hygiene (sustained campaign)

- Credo rule: eager interpolation detection
- Credo rule: `inspect/1` in Logger args without `pretty: false, limit: N`
- Auto-fixer: `Logger.warn` → `Logger.warning`
- Migration script: top 100 modules by Logger volume

### Phase D — Distributed Tracing (future)

- OpenTelemetry SDK integration
- W3C Trace Context propagation in HTTP clients
- Exporter to Jaeger/Honeycomb

---

## 7. Investigation Provenance

Tento audit byl produkován přes 4 paralelní průzkumné agenty (`Explore` subagent_type) v ~7 minutách:

- **Track A**: Logger config (config/*.exs, per-app config, mix.exs deps)
- **Track B**: Telemetry handlers, OpenTelemetry, Phoenix/LiveView/Ecto instrumentation, ErrorLedger architecture
- **Track C**: Logger usage patterns, eager interpolation, inspect/1 risks, async context loss, crash patterns
- **Track D**: Endpoint/router/LiveView/Ecto/Channel/Task/MCP/OSINT observability gaps

Detailní raw findings z těchto stop jsou v session memory. Report výše je syntéza.

---

**Generated**: 2026-05-07 by ARCHER SUPREME parallel investigation
**Companion docs**: `logger-observability.md`, `logger-metadata.md`, `runbooks/debugging-production.md`
