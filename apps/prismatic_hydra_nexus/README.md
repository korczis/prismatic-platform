# Prismatic Hydra Nexus (`prismatic_hydra_nexus`)

## Abstract

Prismatic Hydra Nexus is the coordination layer between Prismatic Hydra (intelligence pipeline) and Prismatic Nexus (entity resolution). It bridges continuous intelligence gathering with unified entity resolution by conducting pipeline output through entity emission, type detection, confidence assignment, and resolution dispatching. The system transforms raw adapter outputs into canonical entities with evidence chains.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Intelligence pipelines produce raw, potentially duplicate records from 127+ sources. Entity resolution systems consume these records and produce canonical entities. The coordination between these systems requires reliable entity type detection, confidence-calibrated evidence creation, and resolution dispatching with metrics tracking.

### 1.2 Algorithmic Approach

- **Entity Type Detection**: Category-aware heuristics (Czech: ICO->company, jmeno->person; Global: domain/IP/email; Sanctions: always person)
- **Confidence Calibration**: Source-category-based confidence assignment (Sanctions: 0.98, Czech: 0.95, EU/UK/US: 0.90, Global: 0.75, Universal: 0.70)
- **Conductor Pattern**: Orchestrated handoff with metrics tracking (entities emitted, adapters processed)

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Hydra Nexus] --> B[Conductor]
    B --> C[Entity Emitter]
    C --> D[Type Detector]
    C --> E[Confidence Assigner]
    C --> F[Evidence Creator]
    F --> G[Nexus Entity Store]
```

### 2.2 Supervision Tree

```
PrismaticHydraNexus.Supervisor
  PrismaticHydraNexus.Supervision.CoordinationSupervisor
    PrismaticHydraNexus.Coordination.Conductor (GenServer)
    PrismaticHydraNexus.Coordination.EntityEmitter (GenServer)
```

### 2.3 Data Flow

1. Raw adapter output arrives at the Conductor
2. Conductor delegates to EntityEmitter for transformation
3. EntityEmitter detects entity type from raw data keys and category
4. Evidence created with category-calibrated confidence
5. Canonical entity created and stored in Nexus Entity Store
6. Conductor metrics updated (entities_emitted, adapters_processed)

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticHydraNexus`: Main facade module
- `PrismaticHydraNexus.Coordination.Conductor`: Pipeline-to-resolution orchestration with metrics
- `PrismaticHydraNexus.Coordination.EntityEmitter`: Raw data to canonical entity transformation
- `PrismaticHydraNexus.Resolution.Dispatcher`: Resolution strategy routing
- `PrismaticHydraNexus.Resolution.Subscriber`: Resolved entity notification
- `PrismaticHydraNexus.Resolution.Pipeline.Producer`: GenStage producer

### 3.2 State Management

- **Conductor State**: GenServer tracking active sessions and metrics counters
- **Emitter State**: Stateless transformation (type detection and confidence assignment are pure functions)

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec coordinate(pipeline_output :: map()) :: {:ok, result()} | {:error, reason()}

# Conductor API
@spec process_adapter_output(adapter :: String.t(), category :: atom(), data :: map()) :: {:ok, count()} | {:error, reason()}
@spec metrics() :: map()

# Entity Emitter API
@spec emit_entity(type :: atom(), name :: String.t(), identifiers :: map(), source :: String.t(), category :: atom(), raw_data :: map()) :: {:ok, entity()}
```

---

## 5. Platform Integration

- **[Prismatic Nexus](../prismatic_nexus/README.md)**: Entity resolution engine (destination)
- **[Prismatic Hydra](../prismatic_hydra/README.md)**: Intelligence pipeline engine (source)
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/hydra_nexus/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_hydra_nexus, in_umbrella: true}
```

### 6.2 Examples

```elixir
# Process raw adapter output
{:ok, count} = PrismaticHydraNexus.Coordination.Conductor.process_adapter_output(
  "czech_ares", :czech, %{name: "Navigara AI s.r.o.", ico: "21893641"}
)

# Check metrics
metrics = PrismaticHydraNexus.Coordination.Conductor.metrics()
```

### 6.3 Testing

```bash
cd apps/prismatic_hydra_nexus && mix test
# 29 tests, 0 failures
```

---

## 7. References

- [Entity Resolution](https://en.wikipedia.org/wiki/Record_linkage)
- [Mediator Pattern](https://en.wikipedia.org/wiki/Mediator_pattern)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
