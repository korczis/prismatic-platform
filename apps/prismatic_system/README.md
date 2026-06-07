# Prismatic System — nervová soustava platformy: crash intelligence a self-healing

## 🇨🇿 Manažerské shrnutí

`prismatic_system` je centrální nervová soustava Prismatic platformy — engine pro celoplatformní system intelligence a self-healing. Sbírá hrubé systémové signály (crashy, varování, výkonnostní degradace, drift konfigurace), klasifikuje je, analyzuje root cause, automaticky se pokouší o nápravu a v reálném čase je broadcastuje konzumentům. Bez této vrstvy by signály padaly do logů a operátoři by museli ručně diagnostikovat a obnovovat služby.

Architektura stojí na šesti spolupracujících GenServerech pod vlastním supervizorem: **CrashIntelligence** (rozpoznávání patternů, atribuce příčin, sledování opakování), **EventRouter** (topic-based dispatch s prioritami a registry subscriberů), **AutoHeal** (rule-driven engine s eskalačními tiery: restart → rekonfigurace → izolace → eskalace), **PersistentStore** (ETS archiv s retencí pro post-mortem), **StreamBroadcaster** (Phoenix.PubSub bridge pro live konzumenty) a **LoggerHandler** (custom Erlang `:logger` handler). Všechny události jsou kanonizovány do struktury `Events.SystemEvent` (typ, severity, zdroj, metadata, timestamp).

Veřejné API (`status/0`, `emit_event/4`, `get_crash_report/1`, `heal/1`, `query_events/1`) plus REST endpointy `/api/v1/system/*` umožňují integraci s libovolnou částí platformy. Klíčoví konzumenti: Prismatic Safety (Quality Floor Guardian), Prismatic Performance (degradace), Prismatic Disaster Recovery (eskalace). Telemetry události pokrývají emit/route/persist/broadcast a celý heal cyklus. Cílové parametry: 10 000 událostí/s, latence zpracování pod 10 ms, response na heal pod 60 s, 80% kompresní efektivita storage. Aplikace transformuje pasivní logování na aktivní samouzdravující smyčku.

## Original English content

# Prismatic System (`prismatic_system`)

## Abstract

Prismatic System is the platform-wide system intelligence and self-healing engine for the Prismatic Platform. It provides crash intelligence analysis, structured event routing, automatic healing of degraded services, persistent event storage, real-time stream broadcasting, and custom logger integration. The system serves as the central nervous system for platform health, transforming raw system events into actionable intelligence and automated recovery actions.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Large distributed platforms generate continuous streams of system events -- crashes, warnings, performance degradation, configuration drift. Without centralized intelligence, these signals are lost in logs and operators must manually diagnose and recover services. Prismatic System automates this cycle: capture, classify, diagnose, heal, and broadcast.

### 1.2 Algorithmic Approach

- **Crash Intelligence**: Pattern-based crash classification with root cause attribution and recurrence tracking
- **Event Routing**: Topic-based event dispatch with priority ordering and subscriber management
- **Auto-Heal**: Rule-driven recovery engine with escalation tiers (restart, reconfigure, isolate, escalate)
- **Stream Broadcasting**: PubSub-based real-time event streaming to all platform consumers

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[PrismaticSystem Facade] --> B[CrashIntelligence]
    A --> C[EventRouter]
    A --> D[AutoHeal]
    A --> E[PersistentStore]
    A --> F[StreamBroadcaster]
    A --> G[LoggerHandler]
    C --> H[Events.SystemEvent]
    F --> I[Phoenix.PubSub]
```

### 2.2 Supervision Tree

```
PrismaticSystem.Application (Supervisor)
  PrismaticSystem.CrashIntelligence (GenServer)
  PrismaticSystem.EventRouter (GenServer)
  PrismaticSystem.AutoHeal (GenServer)
  PrismaticSystem.PersistentStore (GenServer + ETS)
  PrismaticSystem.StreamBroadcaster (GenServer + PubSub)
```

### 2.3 Data Flow

1. System events originate from OTP logger, telemetry, or direct emission
2. LoggerHandler intercepts Erlang logger events and converts to SystemEvent structs
3. EventRouter classifies and dispatches events to registered handlers by topic
4. CrashIntelligence analyzes crash events for root cause, patterns, and recurrence
5. AutoHeal evaluates crash intelligence and applies recovery strategies
6. PersistentStore archives all events to ETS for post-mortem analysis
7. StreamBroadcaster pushes real-time events to PubSub subscribers

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticSystem`: Main facade with system status, health, and event emission
- `PrismaticSystem.CrashIntelligence`: Crash pattern analysis, root cause attribution, recurrence detection
- `PrismaticSystem.EventRouter`: Topic-based event dispatch with priority and subscriber management
- `PrismaticSystem.AutoHeal`: Rule-driven service recovery with escalation tiers
- `PrismaticSystem.PersistentStore`: ETS-backed event archive with query and retention policies
- `PrismaticSystem.StreamBroadcaster`: Phoenix.PubSub real-time event broadcasting
- `PrismaticSystem.LoggerHandler`: Custom Erlang `:logger` handler converting log events to SystemEvents
- `PrismaticSystem.Events.SystemEvent`: Canonical event struct with type, severity, source, metadata, and timestamp

### 3.2 State Management

- **CrashIntelligence**: GenServer tracking crash patterns, frequency windows, and root cause maps
- **EventRouter**: GenServer with subscriber registry (topic -> handler mappings)
- **PersistentStore**: ETS table with ordered event storage and configurable retention
- **StreamBroadcaster**: Stateless PubSub bridge using Phoenix.PubSub

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec status() :: map()
@spec emit_event(type :: atom(), severity :: atom(), source :: String.t(), metadata :: map()) :: :ok
@spec get_crash_report(source :: String.t()) :: {:ok, report()} | {:error, reason()}
@spec heal(target :: atom()) :: {:ok, action()} | {:error, reason()}
@spec query_events(filters :: keyword()) :: [SystemEvent.t()]
```

### 4.2 Telemetry Events

```
[:prismatic_system, :event, :emitted | :routed | :persisted | :broadcast]
[:prismatic_system, :crash_intelligence, :crash_detected | :pattern_matched | :root_cause_identified]
[:prismatic_system, :auto_heal, :heal_started | :heal_succeeded | :heal_failed | :escalated]
```

---

## 5. Platform Integration

- **[Prismatic](../prismatic/README.md)**: Core platform coordination (primary dependency)
- **[Prismatic Safety](../prismatic_safety/README.md)**: Quality Floor Guardian uses system events
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/system/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_system, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Emit a system event
PrismaticSystem.emit_event(:service_degraded, :warning, "prismatic_hydra", %{
  latency_ms: 5200,
  threshold_ms: 1000
})

# Query recent crash events
crashes = PrismaticSystem.query_events(type: :crash, since: ~U[2026-03-01 00:00:00Z])

# Get crash intelligence report
{:ok, report} = PrismaticSystem.get_crash_report("prismatic_nexus")

# Trigger auto-heal for a service
{:ok, action} = PrismaticSystem.heal(:prismatic_hydra)

# Subscribe to real-time system events
Phoenix.PubSub.subscribe(PrismaticSystem.PubSub, "system:events")
```

### 6.3 Testing

```bash
cd apps/prismatic_system && mix test
```

---

## 7. References

- [Erlang Logger](https://www.erlang.org/doc/apps/kernel/logger.html)
- [Self-Healing Systems](https://en.wikipedia.org/wiki/Self-healing_system)
- [Event-Driven Architecture](https://en.wikipedia.org/wiki/Event-driven_architecture)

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

- [`prismatic`](../prismatic/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_health`](../prismatic_health/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticSystem`
- `PrismaticSystem.Application`
- `PrismaticSystem.AutoHeal`
- `PrismaticSystem.CrashIntelligence`
- `PrismaticSystem.EventRouter`
- `PrismaticSystem.Events.SystemEvent`
- `PrismaticSystem.LoggerHandler`
- `PrismaticSystem.PersistentStore`
- `PrismaticSystem.StreamBroadcaster`
<!-- /RDME:MODULE-INDEX -->
