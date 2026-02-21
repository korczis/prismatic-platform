+++
title = "Domain-Driven Design"
weight = 24
[extra]
category = "architecture"
description = "Software design approach aligning code structure with business domain boundaries"
related_terms = ["bounded-context", "cqrs", "event-sourcing", "adapter-pattern", "message-passing", "pubsub", "behaviour", "ecto", "agent"]
+++

## Definition

Domain-Driven Design (DDD) is a software design methodology, articulated by Eric Evans in his 2003 book of the same name, that places the core business domain at the center of architectural decisions. It emphasizes a ubiquitous language shared between developers and domain experts, strategic decomposition into bounded contexts, and tactical patterns like aggregates, entities, value objects, and domain events to model complex business logic faithfully. DDD is not a technology or a framework -- it is a way of thinking about software that prioritizes understanding the problem domain before choosing implementation strategies.

The methodology operates at two levels. Strategic DDD addresses the large-scale structure: how to decompose a complex domain into manageable [bounded contexts](@/glossary/bounded-context.md), how those contexts communicate, and where to invest modeling effort. Tactical DDD provides patterns for implementing domain logic within a bounded context: aggregates enforce transactional consistency boundaries, entities carry identity through state changes, value objects represent measurements or descriptions without identity, and domain events capture significant occurrences. The strategic level determines system architecture; the tactical level determines code structure within each component.

The Prismatic Platform's umbrella architecture directly reflects DDD principles. Each of the 90+ Elixir apps represents a bounded context with explicit boundaries: `prismatic_perimeter` owns the EASM domain, `prismatic_safety` owns quality enforcement, `prismatic_agents` owns the agent lifecycle, and `prismatic_storage_core` provides the shared kernel of traits and contracts. Cross-context communication uses well-defined protocols and [behaviours](@/glossary/behaviour.md) rather than shared mutable state, enforcing aggregate boundaries at the OTP process level. This alignment between DDD concepts and Elixir/OTP constructs is not coincidental -- both traditions prioritize explicit boundaries, message-based communication, and isolated state.

## Strategic Patterns

### Bounded Contexts

The [bounded context](@/glossary/bounded-context.md) is the primary strategic pattern in DDD. It defines an explicit boundary within which a domain model is internally consistent. Different bounded contexts may use the same terminology with different meanings -- "asset" in `prismatic_perimeter` means an external attack surface element, while in `prismatic_storage_core` it means a storable entity.

| Prismatic App | Bounded Context | Core Domain Concept |
|--------------|-----------------|---------------------|
| `prismatic_perimeter` | External Attack Surface Management | Assets, security ratings, compliance |
| `prismatic_agents` | Agent Lifecycle Management | Agents, tiers, capabilities, missions |
| `prismatic_safety` | Quality Enforcement | Quality gates, violations, healing cycles |
| `prismatic_storage_core` | Storage Contracts | Traits, protocols, behaviours |
| `prismatic_claude` | Session Intelligence | Stack frames, conversation state, session lifecycle |
| `prismatic_web` | User Interface | LiveView pages, components, routes |
| `prismatic_api` | API Gateway | Endpoints, dispatch, OpenAPI specs |

### Context Mapping

Context mapping describes how bounded contexts relate to each other. DDD defines several relationship patterns:

| Relationship | Description | Prismatic Example |
|-------------|-------------|-------------------|
| **Shared Kernel** | Common code shared between contexts | `prismatic_storage_core` traits shared by all storage adapters |
| **Customer-Supplier** | Upstream context serves downstream | `prismatic_perimeter` supplies data to `prismatic_web` |
| **Anti-Corruption Layer** | Translation layer protecting context integrity | Storage adapters translating between domain and persistence models |
| **Published Language** | Documented interface contract | [OpenAPI](@/glossary/openapi.md) spec for `prismatic_api` |
| **Separate Ways** | Contexts with no integration | Independent utility apps |
| **Conformist** | Downstream adopts upstream model | External OSINT provider response schemas |

### Ubiquitous Language

Ubiquitous language is the shared vocabulary between developers and domain experts within a bounded context. In the Prismatic Platform, this language is enforced through multiple mechanisms:

- **Module names**: `PrismaticPerimeter.SecurityRating`, not `PrismaticPerimeter.Score`
- **Function names**: `assess_compliance/2`, not `check/2`
- **AIAD agent definitions**: Agent specs use domain terminology (`security-scanner`, not `agent-42`)
- **Documentation**: CLAUDE.md files in each app document the bounded context's ubiquitous language
- **Glossary**: This glossary itself codifies the platform's ubiquitous language

## Tactical Patterns

### Aggregates

An aggregate is a cluster of domain objects treated as a unit for transactional consistency. External references should only point to the aggregate root; internal objects are accessed through the root.

```elixir
defmodule PrismaticPerimeter.Domain.AttackSurface do
  @moduledoc "Aggregate root for an organization's attack surface."

  defstruct [
    :organization,
    :domains,
    :ip_addresses,
    :certificates,
    :services,
    :assessed_at,
    :version
  ]

  @spec add_discovered_asset(t(), Asset.t()) :: {:ok, t()} | {:error, term()}
  def add_discovered_asset(%__MODULE__{} = surface, asset) do
    with :ok <- validate_asset(asset),
         :ok <- check_duplicate(surface, asset) do
      updated = %{surface |
        domains: maybe_add_domain(surface.domains, asset),
        ip_addresses: maybe_add_ip(surface.ip_addresses, asset),
        version: surface.version + 1
      }
      {:ok, updated}
    end
  end
end
```

In OTP, aggregates map naturally to GenServer processes. Each aggregate instance has its own process with isolated state, enforcing the consistency boundary through the process mailbox -- only one message is processed at a time, providing serialized access without explicit locking.

### Entities and Value Objects

| Concept | Identity | Mutability | Prismatic Example |
|---------|----------|------------|-------------------|
| **Entity** | Has unique identity; tracked through state changes | Mutable (through aggregate) | `Domain`, `IPAddress`, `Agent` |
| **Value Object** | Defined by attributes, not identity; two VOs with same attrs are equal | Immutable | `SecurityGrade`, `RiskScore`, `ComplianceLevel` |

```elixir
# Entity: has identity, tracked through changes
defmodule PrismaticPerimeter.Domain.Asset do
  defstruct [:id, :type, :value, :discovered_at, :last_seen, :confidence]
end

# Value Object: defined by attributes, immutable
defmodule PrismaticPerimeter.Domain.SecurityGrade do
  @enforce_keys [:grade, :score]
  defstruct [:grade, :score]

  def new(:A, score) when score >= 800, do: {:ok, %__MODULE__{grade: :A, score: score}}
  def new(:B, score) when score >= 650, do: {:ok, %__MODULE__{grade: :B, score: score}}
  def new(:C, score) when score >= 500, do: {:ok, %__MODULE__{grade: :C, score: score}}
  def new(:D, score) when score >= 350, do: {:ok, %__MODULE__{grade: :D, score: score}}
  def new(:F, score) when score >= 0, do: {:ok, %__MODULE__{grade: :F, score: score}}
  def new(_, _), do: {:error, :invalid_grade_score_combination}
end
```

### Domain Events

Domain events represent significant occurrences within a bounded context. They are the primary mechanism for cross-context communication, enabling loose coupling between contexts.

| Event | Source Context | Consumer Contexts |
|-------|---------------|-------------------|
| `AssetDiscovered` | `prismatic_perimeter` | `prismatic_web` (dashboard), search index |
| `SecurityRatingCalculated` | `prismatic_perimeter` | `prismatic_web`, compliance engine |
| `QualityViolationDetected` | `prismatic_safety` | `prismatic_claude` (session tracking) |
| `AgentStateChanged` | `prismatic_agents` | `prismatic_web` (agent dashboard) |

Domain events flow between contexts through the platform's [PubSub](@/glossary/pubsub.md) system, maintaining the decoupling that DDD requires between bounded contexts.

## DDD and Elixir/OTP Alignment

The alignment between DDD concepts and Elixir/OTP constructs is remarkably tight:

| DDD Concept | Elixir/OTP Construct | Why It Fits |
|-------------|---------------------|-------------|
| Bounded Context | Umbrella app | Explicit dependency boundaries, separate compilation |
| Aggregate | GenServer process | Serialized state access, isolated failure domain |
| Entity | Struct with ID | Pattern matching, immutable updates via `%{struct \| field: value}` |
| Value Object | Struct without ID | Structural equality, immutability by default |
| Domain Event | [Message passing](@/glossary/message-passing.md) / PubSub | Asynchronous, location-transparent communication |
| Repository | [Ecto](@/glossary/ecto.md) Repo | Query/persistence abstraction, changesets for validation |
| Anti-Corruption Layer | Protocol / Behaviour | Explicit interface contracts, adapter pattern |
| Ubiquitous Language | Module naming | `PrismaticPerimeter.SecurityRating` reads as domain language |

This alignment means DDD patterns in Elixir are not forced abstractions but natural expressions of the language's design philosophy. A GenServer is not "used as" an aggregate -- it inherently provides the properties an aggregate requires.

## Hexagonal Architecture Integration

DDD is frequently combined with hexagonal (ports and adapters) architecture, where the domain model sits at the center and external concerns (databases, APIs, UI) connect through ports (interfaces) and adapters (implementations). The [adapter pattern](@/glossary/adapter-pattern.md) in the Prismatic Platform implements this directly:

```
+----------------------------------------------------------+
|                     Bounded Context                       |
|                                                           |
|  +---------------------------------------------------+   |
|  |              Domain Model (Core)                   |   |
|  |   Aggregates, Entities, Value Objects, Events      |   |
|  +---------------------------------------------------+   |
|         |              |              |                    |
|    [Port: Storage] [Port: Events] [Port: External]        |
|         |              |              |                    |
|  +------+------+  +---+---+  +-------+-------+           |
|  | Ecto Adapter|  | PubSub |  | OSINT Adapter |           |
|  | ETS Adapter |  | Broadway|  | API Adapter   |           |
|  +-------------+  +--------+  +---------------+           |
+----------------------------------------------------------+
```

## Common Anti-Patterns

| Anti-Pattern | Description | DDD Solution |
|-------------|-------------|--------------|
| **Anemic Domain Model** | Domain objects with no behavior, logic in services | Rich domain model with behavior on aggregates |
| **Big Ball of Mud** | No clear boundaries, everything coupled | Strategic decomposition into bounded contexts |
| **Shared Database** | Multiple contexts sharing tables | Each context owns its data; integration through events |
| **Leaky Abstraction** | Internal model exposed to consumers | Anti-corruption layer, published language |
| **God Object** | Single entity managing everything | Aggregate decomposition with clear responsibilities |

## Related Terms

- [Bounded Context](@/glossary/bounded-context.md) -- Primary decomposition unit in DDD, implemented as umbrella apps
- [CQRS](@/glossary/cqrs.md) -- Pattern frequently used within DDD architectures for read/write separation
- [Event Sourcing](@/glossary/event-sourcing.md) -- Persistence pattern aligned with domain events
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Hexagonal architecture implementation for storage and external services
- [Message Passing](@/glossary/message-passing.md) -- Cross-context communication mechanism implementing domain events
- [PubSub](@/glossary/pubsub.md) -- Event distribution system for cross-context integration
- [Behaviour](@/glossary/behaviour.md) -- Callback-based contracts defining port interfaces
- [Ecto](@/glossary/ecto.md) -- Repository pattern implementation for persistence
- [Agent](@/glossary/agent.md) -- AIAD agents modeled using DDD principles within their bounded contexts
- [Pattern Matching](@/glossary/pattern-matching.md) -- Elixir feature enabling expressive domain logic
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM property providing natural aggregate isolation

## See Also

- [Architecture](@/architecture/_index.md) -- Platform domain architecture and strategic design decisions
- [Apps](@/apps/_index.md) -- Bounded context implementations across the umbrella

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)