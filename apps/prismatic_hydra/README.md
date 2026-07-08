# Aplikace Prismatic Hydra — Engine kontinuální zpravodajské pipeline (Prismatic Hydra)

## 🇨🇿 Manažerské shrnutí

### Co je `prismatic_hydra`

`prismatic_hydra` je engine kontinuální zpravodajské pipeline pro Prismatic Platformu. Automaticky objevuje a katalogizuje všech 127 a více OSINT adaptérů napříč sedmi kategoriemi (Czech, Global, Sanctions, EU, UK, US, Universal) a propojuje jejich raw výstupy se sjednoceným modelem entit v `prismatic_nexus` skrze produkčně-grade streamingovou architekturu. Adapter Registry provádí auto-discovery v okamžiku bootu prostřednictvím skenování modulů `PrismaticOsintSources.Adapters.*` a ukládá metadata (capabilities, rate limity, priority) do ETS tabulky pro rychlý přístup. Jádrem jsou Broadway pipeliny s GenStage producer-consumer řetězci, demand-driven dispatchem a tlakem zpětné vazby (backpressure), navržené odděleně pro Czech (34 adaptérů, 5 procesorů), Global (85 adaptérů, 10 procesorů) a Sanctions (3 adaptéry, 3 procesory) datové toky. Schedule Policy definuje per-kategorii polling intervaly, rate limity, priority a backoff strategie.

### Detekce změn a flow control

Hydra implementuje content-addressable detekci změn pomocí SHA-256 fingerprintů s deterministickou kanonizací (Jason.OrderedObject pro stabilní řazení klíčů map), což umožňuje klasifikaci výstupů adaptérů do kategorií `new` (první pozorování), `modified` (změna oproti předchozímu fingerprintu), `confirmed` (data nezměněna), `error` (chyba adaptéru) a `removed` (entita zmizela). Toky chrání třístavový circuit breaker s přechody `closed` → `open` (po pěti po sobě jdoucích selháních) → `half_open` (po 30s recovery timeoutu) → zpět do `closed` nebo `open` podle výsledku testovacího volání. Backpressure modul dynamicky upravuje demand a hloubku fronty na základě stavu okruhu. Selhané operace ukládá Dead Letter Queue (ETS, max 10 000 položek, retence 24 hodin) s retry backoff strategií, filtrováním per-adapter a možností manuálního přehrání či purge.

### Eventní sběrnice a integrace

Změnové události se broadcastují přes Phoenix.PubSub do hierarchických topiců — firehose `hydra:changes` pro všechny události, per-category `hydra:changes:{category}` (například `hydra:changes:czech`), per-adapter `hydra:changes:{adapter_key}` (například `hydra:changes:czech_ares`), per-pipeline `hydra:pipeline:{name}` pro životní cyklus pipeline a `hydra:errors` pro chybové události. Telemetrie skrze `:telemetry` events poskytuje metriky pro každou fázi zpracování (entity batch, monitoring batch, message failed, circuit opened, dead letter enqueued, change emitted). Konzumenti se mohou přihlašovat na libovolnou granularitu — od jednoho adaptéru po celý ekosystém.

### Per-kategorie a stav modulu

Per-kategorie jsou definovány polling intervaly (1–24 hodin), rate limity (20–120 rpm) a priority (1 = sankce nejvyšší, 6 = univerzální nejnižší). Aktuální stav: Phase 1 (Adapter Registry, Schedule Policy, Bridge Infrastructure) a Phase 2 (Broadway Pipelines, Change Detection, Flow Control, Event Emission) jsou kompletní (130 testů, 0 selhání, 0 warnings), Phase 3 (automatický scheduler, NEXUS integrace, LiveView dashboard) je plánovaná. Verze modulu 0.2.0. REST endpointy `/api/v1/hydra/*` poskytují přístup k stavu pipeline, statistikám fingerprintů a konfiguraci. Hydra představuje páteř kontinuální datové akvizice pro celou platformu — od českých veřejných rejstříků přes globální sanctions seznamy až po komerční OSINT zdroje.

## Original English content

# Prismatic Hydra (`prismatic_hydra`)

## Abstract

Prismatic Hydra is the continuous intelligence pipeline engine for the Prismatic Platform. It provides auto-discovery of all 127+ OSINT adapters, Broadway streaming pipelines with backpressure management, content-addressable change detection via SHA-256 fingerprinting, circuit breaker flow control, dead letter queuing, and PubSub event emission. The system bridges raw OSINT adapter capabilities with the unified entity model in Prismatic Nexus through production-grade streaming architecture.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence gathering requires continuous, scheduled data collection from 127+ sources across 7 categories. Each source has different refresh rates, data formats, and reliability characteristics. Hydra provides a unified pipeline framework handling scheduling, backpressure, error recovery, content-addressable change detection, and data normalization.

### 1.2 Algorithmic Approach

- **Broadway Streaming**: GenStage producer-consumer chains with demand-driven dispatch and backpressure
- **Content-Addressable Fingerprinting**: SHA-256 hashing with deterministic canonicalization (Jason.OrderedObject) for change detection
- **Circuit Breaker Flow Control**: 3-state (closed/half-open/open) circuit breaker with dynamic demand adjustment
- **Dead Letter Queue**: ETS-backed persistent storage (max 10K entries, 24h retention) with retry backoff

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Prismatic Hydra] --> B[Adapter Registry]
    A --> C[Schedule Policy]
    A --> D[Czech Pipeline - Broadway]
    A --> E[Global Pipeline - Broadway]
    A --> F[Sanctions Pipeline - Broadway]
    D --> G[Producer]
    D --> H[Processor]
    H --> I[Change Detector]
    H --> J[Event Bus - PubSub]
    A --> K[Backpressure - Circuit Breaker]
    A --> L[Dead Letter Queue]
```

### 2.2 Supervision Tree

```
PrismaticHydra.Supervisor
  PrismaticHydra.Supervision.PipelineSupervisor (one_for_one)
    Phoenix.PubSub (PrismaticHydra.PubSub)
    PrismaticHydra.Bridge.AdapterRegistry (GenServer + ETS)
    PrismaticHydra.Change.Detector (GenServer + ETS)
    PrismaticHydra.Flow.Backpressure (GenServer)
    PrismaticHydra.Flow.DeadLetter (GenServer + ETS)
    PrismaticHydra.Pipeline.CzechPipeline (Broadway - 5 processors, 34 adapters)
    PrismaticHydra.Pipeline.GlobalPipeline (Broadway - 10 processors, 85 adapters)
    PrismaticHydra.Pipeline.SanctionsPipeline (Broadway - 3 processors, 6 adapters)
```

### 2.3 Data Flow

1. Adapter Registry auto-discovers all 127+ OSINT adapters at boot time
2. Schedule Policy determines polling intervals per category (1h-24h)
3. Pipeline Producers generate work items based on schedule
4. Processors invoke adapters with 30s timeout and error handling
5. Change Detector classifies results (new/modified/confirmed/error/removed)
6. Event Bus broadcasts changes to hierarchical PubSub topics
7. Failed operations enter Dead Letter Queue for retry

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticHydra`: Main facade with status and health
- `PrismaticHydra.Bridge.AdapterRegistry`: Auto-discovers and catalogs all OSINT adapters (GenServer + ETS)
- `PrismaticHydra.Bridge.AdapterSpec`: Adapter metadata struct (capabilities, rate limits, priority)
- `PrismaticHydra.Schedule.Policy`: Per-category scheduling rules with backoff
- `PrismaticHydra.Pipeline.CzechPipeline`: Broadway pipeline for 34 Czech adapters
- `PrismaticHydra.Pipeline.GlobalPipeline`: Broadway pipeline for 85 global adapters
- `PrismaticHydra.Pipeline.SanctionsPipeline`: Broadway pipeline for 6 sanctions adapters
- `PrismaticHydra.Pipeline.Producer`: GenStage producer with internal queue
- `PrismaticHydra.Pipeline.Processor`: Adapter invocation with change detection
- `PrismaticHydra.Change.Fingerprint`: Content-addressable SHA-256 hashing
- `PrismaticHydra.Change.Detector`: Diff engine with 5 classification types
- `PrismaticHydra.Flow.Backpressure`: Circuit breaker with demand adjustment
- `PrismaticHydra.Flow.DeadLetter`: Failed operation storage with retry
- `PrismaticHydra.Emit.EventBus`: Phoenix.PubSub broadcasting

### 3.2 Adapter Categories

| Category | Adapters | Priority | Poll Interval | Rate Limit |
|----------|----------|----------|---------------|------------|
| Czech | 34 | 2 | 6 hours | 60 rpm |
| Global | 85 | 5 | 24 hours | 30 rpm |
| Sanctions | 3 | 1 (highest) | 12 hours | 20 rpm |
| EU | 1 | 3 | 12 hours | 30 rpm |
| UK | 1 | 4 | 24 hours | 30 rpm |
| US | 1 | 4 | 24 hours | 30 rpm |
| Universal | 2 | 6 | 1 hour | 120 rpm |

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec status() :: map()
@spec start_pipeline(config :: map()) :: {:ok, pid()} | {:error, reason()}
@spec pipeline_status(pipeline :: atom()) :: {:ok, status()} | {:error, reason()}
```

### 4.2 Events & Messages

| Topic | Description |
|-------|-------------|
| `hydra:changes` | Firehose - all change events |
| `hydra:changes:{category}` | Per-category changes |
| `hydra:changes:{adapter_key}` | Per-adapter changes |
| `hydra:pipeline:{name}` | Pipeline lifecycle events |
| `hydra:errors` | Error events for monitoring |

---

## 5. Platform Integration

- **[Prismatic Nexus](../prismatic_nexus/README.md)**: Entity resolution destination
- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: Source adapters (127+)
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/hydra/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_hydra, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Subscribe to real-time change events
PrismaticHydra.Emit.EventBus.subscribe("hydra:changes:czech")

# Check status
PrismaticHydra.status()

# Check circuit breaker state
PrismaticHydra.Flow.Backpressure.circuit_state(:czech)
```

### 6.3 Testing

```bash
cd apps/prismatic_hydra && mix test
# 130 tests, 0 failures
```

---

## 7. References

- [Broadway - Concurrent Data Processing](https://hexdocs.pm/broadway/)
- [Circuit Breaker Pattern](https://martinfowler.com/bliki/CircuitBreaker.html)
- [Content-Addressable Storage](https://en.wikipedia.org/wiki/Content-addressable_storage)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_nexus`](../prismatic_nexus/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticHydra`
- `PrismaticHydra.Application`
- `PrismaticHydra.Bridge.AdapterRegistry`
- `PrismaticHydra.Bridge.AdapterSpec`
- `PrismaticHydra.Change.Detector`
- `PrismaticHydra.Change.Fingerprint`
- `PrismaticHydra.Emit.EventBus`
- `PrismaticHydra.Flow.Backpressure`
- `PrismaticHydra.Flow.DeadLetter`
- `PrismaticHydra.Pipeline.CzechPipeline`
- `PrismaticHydra.Pipeline.GlobalPipeline`
- `PrismaticHydra.Pipeline.Processor`
- `PrismaticHydra.Pipeline.Producer`
- `PrismaticHydra.Pipeline.SanctionsPipeline`
- `PrismaticHydra.Schedule.Policy`
- `PrismaticHydra.Supervision.PipelineSupervisor`
<!-- /RDME:MODULE-INDEX -->
