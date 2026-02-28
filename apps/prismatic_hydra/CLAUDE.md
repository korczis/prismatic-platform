# CLAUDE.md - Prismatic Hydra

## Overview

`prismatic_hydra` is the Continuous Intelligence Pipeline for the Prismatic Platform.
It provides auto-discovery of all 127+ OSINT adapters, Broadway streaming pipelines,
content-addressable change detection, backpressure with circuit breakers, dead letter
queuing, and PubSub event emission -- connecting adapters to the Nexus entity
resolution system in a production-grade streaming architecture.

**Status**: Phase 2 Complete - Pipeline Core Operational
**Version**: 0.2.0
**Tests**: 130 tests, 0 failures, 0 warnings

## Purpose

PrismaticHydra bridges the gap between raw OSINT adapter capabilities and the
unified entity model in PrismaticNexus. It provides:

- **Adapter Registry** - Auto-discovers all 127+ OSINT adapters at boot time
- **Adapter Spec** - Metadata and capability description for each adapter
- **Schedule Policy** - Per-category scheduling rules (rate, priority, TTL, backoff)
- **Broadway Pipelines** - Streaming pipelines for Czech (34), Global (85), and Sanctions (6) adapters
- **Change Detection** - Content-addressable SHA-256 fingerprinting with diff classification
- **Backpressure & Flow Control** - Circuit breaker pattern with dynamic demand adjustment
- **Dead Letter Queue** - ETS-backed persistent storage for failed operations with retry policies
- **Event Bus** - Phoenix.PubSub real-time change event broadcasting

## Architecture

### Phase 1: Bridge Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Bridge.AdapterRegistry` | Discovers and catalogs all adapters from `PrismaticOsintSources.Adapters.*` (GenServer + ETS) |
| `PrismaticHydra.Bridge.AdapterSpec` | Adapter metadata struct (capabilities, rate limits, priority) |

### Phase 1: Schedule Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Schedule.Policy` | Per-category scheduling rules with backoff strategies |

### Phase 2: Pipeline Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Pipeline.CzechPipeline` | Broadway pipeline: 5 processors, entity/monitoring batchers, 34 Czech adapters |
| `PrismaticHydra.Pipeline.GlobalPipeline` | Broadway pipeline: 10 processors, entity/monitoring batchers, 85 global adapters |
| `PrismaticHydra.Pipeline.SanctionsPipeline` | Broadway pipeline: 3 processors, entity/alert/monitoring batchers, 6 sanctions adapters |
| `PrismaticHydra.Pipeline.Producer` | GenStage producer with internal queue, demand-driven dispatch, category filtering |
| `PrismaticHydra.Pipeline.Processor` | Adapter invocation with 30s timeout, change detection, error handling, event emission |

### Phase 2: Change Detection Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Change.Fingerprint` | Content-addressable SHA-256 hashing with deterministic canonicalization (Jason.OrderedObject) |
| `PrismaticHydra.Change.Detector` | Diff engine with classifications: new, modified, confirmed, error, removed (GenServer + ETS) |

### Phase 2: Flow Control Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Flow.Backpressure` | Circuit breaker (closed/half_open/open), queue depth adjustment, recovery timeout (GenServer) |
| `PrismaticHydra.Flow.DeadLetter` | Failed operation storage (max 10K entries, 24h retention), retry with backoff (GenServer + ETS) |

### Phase 2: Event Emission Layer

| Module | Purpose |
|--------|---------|
| `PrismaticHydra.Emit.EventBus` | Phoenix.PubSub broadcasting to hierarchical topics (firehose, category, adapter, pipeline, errors) |

### Adapter Categories (7)

| Category | Adapters | Priority | Poll Interval | Rate Limit |
|----------|----------|----------|---------------|------------|
| Czech | 34 | 2 | 6 hours | 60 rpm |
| Global | 85 | 5 | 24 hours | 30 rpm |
| Sanctions | 3 | 1 (highest) | 12 hours | 20 rpm |
| EU | 1 | 3 | 12 hours | 30 rpm |
| UK | 1 | 4 | 24 hours | 30 rpm |
| US | 1 | 4 | 24 hours | 30 rpm |
| Universal | 2 | 6 | 1 hour | 120 rpm |

## Supervision Tree

```
PrismaticHydra.Supervisor
  PrismaticHydra.Supervision.PipelineSupervisor (one_for_one)
    Phoenix.PubSub (PrismaticHydra.PubSub)
    PrismaticHydra.Bridge.AdapterRegistry (GenServer + ETS)
    PrismaticHydra.Change.Detector (GenServer + ETS)
    PrismaticHydra.Flow.Backpressure (GenServer)
    PrismaticHydra.Flow.DeadLetter (GenServer + ETS)
    --- Broadway pipelines started on-demand ---
    PrismaticHydra.Pipeline.CzechPipeline (Broadway)
    PrismaticHydra.Pipeline.GlobalPipeline (Broadway)
    PrismaticHydra.Pipeline.SanctionsPipeline (Broadway)
```

## Change Detection Flow

```
Adapter Result
  -> Fingerprint.generate(data)           # SHA-256 content hash
  -> Detector.detect(adapter, entity, data) # Compare with stored fingerprint
  -> Classification:
       :new       = First observation
       :modified  = Data changed since last poll
       :confirmed = Data unchanged (same fingerprint)
       :error     = Adapter returned error
       :removed   = Entity no longer present
  -> EventBus.emit_change(...)            # Broadcast to PubSub topics
```

## Circuit Breaker States

```
:closed (normal)  --[5 consecutive failures]--> :open (stopped)
:open (stopped)   --[30s recovery timeout]---> :half_open (testing)
:half_open (test) --[success]----------------> :closed (normal)
:half_open (test) --[failure]----------------> :open (stopped)
```

## Event Topics

| Topic | Description |
|-------|-------------|
| `hydra:changes` | Firehose - all change events |
| `hydra:changes:{category}` | Per-category (e.g., `hydra:changes:czech`) |
| `hydra:changes:{adapter_key}` | Per-adapter (e.g., `hydra:changes:czech_ares`) |
| `hydra:pipeline:{name}` | Pipeline lifecycle (e.g., `hydra:pipeline:czech`) |
| `hydra:errors` | Error events for monitoring |

## Usage

```elixir
# -- Phase 1: Adapter Discovery --

# List all discovered adapters
PrismaticHydra.Bridge.AdapterRegistry.list_all()

# Filter by category
PrismaticHydra.Bridge.AdapterRegistry.list_by_category(:czech)

# Get scheduling policy
policy = PrismaticHydra.Schedule.Policy.for_category(:czech)
policy.poll_interval_seconds  # => 21600
policy.rate_limit_rpm         # => 60

# -- Phase 2: Pipeline Operations --

# Get pipeline status (includes Phase 2 systems)
PrismaticHydra.status()
# => %{version: "0.2.0", adapter_registry: ..., change_detector: ...,
#       dead_letter: ..., backpressure: ...}

# Subscribe to real-time change events
PrismaticHydra.Emit.EventBus.subscribe("hydra:changes")
PrismaticHydra.Emit.EventBus.subscribe("hydra:changes:czech")

# Check change detection stats
PrismaticHydra.Change.Detector.stats()
# => %{total_fingerprints: 1234, table: ..., memory_bytes: ...}

# Check dead letter queue
PrismaticHydra.Flow.DeadLetter.stats()
# => %{total_entries: 5, by_adapter: %{"czech_ares" => 3}, by_error: %{...}}

# Check backpressure/circuit breaker status
PrismaticHydra.Flow.Backpressure.status()
PrismaticHydra.Flow.Backpressure.circuit_state(:czech)

# Generate fingerprint for data
PrismaticHydra.Change.Fingerprint.generate(%{name: "ACME", ico: "12345678"})
# => "a1b2c3d4..."  (deterministic SHA-256)

# Detect changes
{:ok, change} = PrismaticHydra.Change.Detector.detect("czech_ares", "12345678", data)
# => %{classification: :modified, previous_fingerprint: "...", current_fingerprint: "..."}
```

## Dependencies

- `jason` - JSON encoding (including OrderedObject for deterministic serialization)
- `telemetry` - Metrics emission
- `broadway` ~> 1.1 - Streaming pipeline infrastructure
- `phoenix_pubsub` ~> 2.1 - Event broadcasting
- `prismatic_nexus` - Entity model (in umbrella)

## Telemetry Events

| Event | Description |
|-------|-------------|
| `[:prismatic_hydra, :czech_pipeline, :entity_batch_processed]` | Czech entity batch completed |
| `[:prismatic_hydra, :czech_pipeline, :monitoring_batch]` | Czech monitoring batch |
| `[:prismatic_hydra, :czech_pipeline, :message_failed]` | Czech pipeline message failure |
| `[:prismatic_hydra, :global_pipeline, ...]` | Global pipeline events (same pattern) |
| `[:prismatic_hydra, :sanctions_pipeline, ...]` | Sanctions pipeline events (same pattern) |
| `[:prismatic_hydra, :change_detector, :detector_started]` | Detector initialized |
| `[:prismatic_hydra, :change_detector, :detector_cleared]` | Fingerprint store cleared |
| `[:prismatic_hydra, :backpressure, :circuit_opened]` | Circuit breaker opened |
| `[:prismatic_hydra, :backpressure, :circuit_reset]` | Circuit breaker reset |
| `[:prismatic_hydra, :dead_letter, :entry_enqueued]` | Failed operation queued |
| `[:prismatic_hydra, :dead_letter, :entry_retried]` | Dead letter entry retried |
| `[:prismatic_hydra, :dead_letter, :entries_purged]` | Old entries purged |
| `[:prismatic_hydra, :event_bus, :change_emitted]` | Change event broadcast |
| `[:prismatic_hydra, :event_bus, :pipeline_event_emitted]` | Pipeline lifecycle event |
| `[:prismatic_hydra, :event_bus, :error_emitted]` | Error event broadcast |

## Testing

```bash
cd apps/prismatic_hydra && mix test
# 130 tests, 0 failures

# Phase 1 tests (57):
#   - AdapterRegistry discovery, filtering, lookup
#   - AdapterSpec struct validation
#   - Schedule.Policy category rules, staleness, backoff
#
# Phase 2 tests (73):
#   - Fingerprint: deterministic hashing, canonicalization, batch, map key ordering
#   - Detector: new/modified/confirmed classification, error recording, batch, stats
#   - Backpressure: circuit breaker states, demand computation, queue depth, recovery
#   - DeadLetter: enqueue, list, get, retry, remove, purge, adapter filtering, stats
#   - EventBus: subscribe/unsubscribe, change/pipeline/error emission, batch, topic routing
#   - Producer: message enqueue, queue depth, category filtering
#   - Processor: success/failure processing, change classification, dead letter, circuit open
```

## Phase Roadmap

| Phase | Status | Scope |
|-------|--------|-------|
| Phase 1 | Complete | Adapter Registry, Schedule Policy, Bridge Infrastructure |
| Phase 2 | Complete | Broadway Pipelines, Change Detection, Flow Control, Event Emission |
| Phase 3 | Planned | Scheduler (automatic polling), NEXUS Integration, LiveView Dashboard |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
