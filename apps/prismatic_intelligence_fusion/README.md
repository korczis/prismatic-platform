# Aplikace Prismatic Intelligence Fusion — Centrum cross-system zpravodajské fúze (Prismatic Intelligence Fusion)

## 🇨🇿 Manažerské shrnutí

`prismatic_intelligence_fusion` je centrum cross-system zpravodajské korelace a integrace v rámci Prismatic Platformy. Propojuje subsystémy OSINT, Due Diligence (DD), Academy a Storage do jednotného produktu prostřednictvím aktualizací znalostního grafu, koordinace investigativních session, přemostění PubSub událostí a monitorování zdraví produkční pipeline. Izolované signály mají omezenou hodnotu — fúze přes domény násobí hodnotu zpravodajství díky korelaci, detekci kontradikcí a Bayesianské agregaci konfidence z nezávislých zdrojů.

Architektura je založena na OTP supervision tree s GenServer komponentami: SessionRegistry (ETS-backed sub-millisecond lookups), SessionSupervisor (DynamicSupervisor pro až 100 souběžných session), PubSubBridge (cross-system event routing), OsintAdapter (napojení na `PrismaticOsintCore.ToolRegistry`), DdIntegrator (vytváření DD entit přes `PrismaticDd.Entity.Store`), AcademyContextInjector (generování learning cases) a KnowledgeGraphUpdater (real-time aktualizace KuzuDB grafu). Trinity Gate Verifier provádí třívrstvou epistemickou verifikaci (graph, rule, logic) s úrovněmi strict/standard/permissive.

Investigativní session prochází pěti fázemi: initializing → osint_running → dd_processing → academy_generating → complete. Každá fáze publikuje události do `intelligence:fusion:{session_id}` a globálního topicu pro real-time koordinaci. Modul má 100% pokrytí testy a všechny veřejné funkce jsou automaticky vystaveny na `/api/v1/intelligence_fusion/*` přes `prismatic_api`. Verze 2.0.0, produkční stav.

## Original English content

# Prismatic Intelligence Fusion (`prismatic_intelligence_fusion`)

## Abstract

Prismatic Intelligence Fusion is the cross-system intelligence correlation and integration hub of the Prismatic Platform. It bridges OSINT, Due Diligence (DD), Academy, and Storage subsystems to create unified intelligence products through knowledge graph updating, session coordination, PubSub event bridging, and production health monitoring. The system fuses signals from multiple intelligence domains into actionable insights with full provenance tracking.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence from disparate sources (OSINT adapters, DD pipelines, academic research, storage queries) must be correlated and fused to produce actionable intelligence. Isolated signals provide limited value; cross-domain fusion multiplies intelligence value through correlation, contradiction detection, and confidence aggregation.

### 1.2 Algorithmic Approach

- **Knowledge Graph Fusion**: Merging entity and relationship data from multiple sources into a unified graph
- **Cross-Domain Correlation**: Statistical correlation of signals across OSINT, DD, and Academy domains
- **Confidence Aggregation**: Bayesian-inspired confidence fusion from multiple independent sources
- **Session Coordination**: Maintaining investigation context across subsystem boundaries

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Intelligence Fusion Facade] --> B[Knowledge Graph Updater]
    A --> C[Session Coordinator]
    A --> D[PubSub Bridge]
    A --> E[DD Integrator]
    A --> F[Academy Context Injector]
    A --> G[Production Health Monitor]
    A --> H[Telemetry]
    B --> I[Prismatic Core]
    E --> J[Prismatic DD]
    F --> K[Prismatic Academy]
    D --> L[Prismatic OSINT Core]
```

### 2.2 Supervision Tree

The fusion pipeline uses a supervision tree with the Knowledge Graph Updater and Session Coordinator as core supervised workers, with the PubSub Bridge handling cross-system event routing.

### 2.3 Data Flow

1. Intelligence signals arrive via PubSub Bridge from OSINT, DD, and Academy subsystems
2. DD Integrator normalizes DD pipeline outputs for fusion
3. Academy Context Injector enriches signals with educational context
4. Knowledge Graph Updater merges entities and relationships into the unified graph
5. Session Coordinator maintains investigation state across subsystems
6. Production Health Monitor ensures fusion pipeline availability

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticIntelligenceFusion`: Main facade module
- `PrismaticIntelligenceFusion.KnowledgeGraphUpdater`: Unified knowledge graph maintenance
- `PrismaticIntelligenceFusion.SessionCoordinator`: Cross-system investigation sessions
- `PrismaticIntelligenceFusion.PubsubBridge`: Event routing between subsystems
- `PrismaticIntelligenceFusion.DdIntegrator`: DD pipeline output normalization
- `PrismaticIntelligenceFusion.AcademyContextInjector`: Educational context enrichment
- `PrismaticIntelligenceFusion.ProductionHealthMonitor`: Pipeline health monitoring
- `PrismaticIntelligenceFusion.Telemetry`: Observability events

### 3.2 State Management

- **Knowledge Graph**: Maintained in storage layer via Prismatic Storage Core
- **Sessions**: GenServer-managed investigation sessions with cross-system references
- **Event Buffer**: PubSub bridge maintains event buffer for reliable delivery

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec fuse_intelligence(signals :: [signal()]) :: {:ok, fused_result()} | {:error, reason()}
@spec start_investigation(params :: map()) :: {:ok, session_id()} | {:error, reason()}
@spec get_entity_graph(entity_id :: String.t()) :: {:ok, graph()} | {:error, reason()}
```

### 4.2 Events & Messages

- `[:intelligence_fusion, :signal, :received | :correlated | :fused]`
- `[:intelligence_fusion, :session, :started | :completed]`
- `[:intelligence_fusion, :graph, :updated]`

---

## 5. Platform Integration

- **[Prismatic Core](../prismatic/README.md)**: Core entity and graph primitives
- **[Prismatic DD](../prismatic_dd/README.md)**: Due Diligence pipeline integration
- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: OSINT adapter signals
- **[Prismatic Academy](../prismatic_academy/README.md)**: Educational context injection
- **[Prismatic Storage Core](../prismatic_storage_core/README.md)**: Persistent storage abstraction
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/intelligence_fusion/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_intelligence_fusion, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :prismatic_intelligence_fusion,
  graph_update_interval: :timer.seconds(30),
  pubsub_topics: ["osint:*", "dd:*", "academy:*"],
  health_check_interval: :timer.seconds(10)
```

---

## 7. References

- [Intelligence Fusion](https://en.wikipedia.org/wiki/Intelligence_analysis#Fusion)
- [Knowledge Graph Construction](https://en.wikipedia.org/wiki/Knowledge_graph)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
