+++
title = "Bounded Context"
weight = 23
[extra]
category = "architecture"
description = "Explicit boundary within which a domain model is defined and consistent"
related_terms = ["domain-driven-design", "cqrs", "message-passing", "pubsub", "behaviour", "adapter-pattern", "event-sourcing", "process-isolation"]
+++

## Definition

A bounded context is a strategic [Domain-Driven Design](@/glossary/domain-driven-design.md) pattern that defines an explicit boundary around a domain model where all terms, rules, and relationships are internally consistent. Within the boundary, every concept has a precise, unambiguous meaning. Across boundaries, the same word may mean entirely different things -- and this is not a defect but a deliberate design choice that allows each context to model its domain with maximum fidelity without being constrained by the modeling decisions of other contexts. The bounded context is DDD's primary tool for managing complexity in large systems: rather than attempting a single unified model of an entire business (which inevitably becomes an inconsistent compromise), the system is decomposed into contexts that each own their piece of the domain.

The concept addresses a fundamental problem in software design: as systems grow, a single data model becomes a source of coupling and confusion. When the marketing team, the security team, and the infrastructure team all need to refer to a "customer," they mean different things. Marketing's customer has demographics and engagement scores. Security's customer has risk ratings and compliance postures. Infrastructure's customer has resource quotas and billing tiers. A bounded context allows each team (and each subsystem) to model "customer" as they understand it, with communication between contexts happening through well-defined interfaces rather than shared internal models.

In the Prismatic Platform, each umbrella app functions as a bounded context. The `prismatic_perimeter` context defines "asset" as an external attack surface element (a domain, IP address, certificate, or service exposed to the internet), while `prismatic_storage_core` defines it as a storable entity conforming to the `Storable` trait. These are not competing definitions -- they are context-appropriate definitions. Communication between these contexts flows through Elixir [protocols](@/glossary/plug.md) and [behaviours](@/glossary/behaviour.md) defined in `prismatic_storage_core`, which acts as the shared kernel providing traits and contracts without imposing domain-specific semantics.

## Context Boundaries in the Prismatic Platform

### Umbrella Apps as Bounded Contexts

The Prismatic Platform's 90+ umbrella apps map directly to bounded contexts. Each app has:

- **Its own `mix.exs`**: Declaring explicit dependencies on other contexts
- **Its own namespace**: `PrismaticPerimeter.*`, `PrismaticAgents.*`, `PrismaticSafety.*`
- **Its own `CLAUDE.md`**: Documenting the context's ubiquitous language and responsibilities
- **Its own tests**: Verifying context-internal behavior independently
- **Its own quality DNA**: Tracking quality metrics within the context boundary

| Context (App) | Domain | Core Entities | Ubiquitous Language |
|--------------|--------|---------------|---------------------|
| `prismatic_perimeter` | EASM | Asset, SecurityRating, ComplianceAssessment | "discover," "assess," "rate" |
| `prismatic_agents` | Agent Management | Agent, Tier, Mission, Capability | "deploy," "execute," "evolve" |
| `prismatic_safety` | Quality Enforcement | QualityGate, Violation, HealingCycle | "enforce," "detect," "heal" |
| `prismatic_storage_core` | Storage Contracts | Trait, Protocol, Behaviour | "store," "retrieve," "adapt" |
| `prismatic_storage_ets` | ETS Storage | Table, Cache, TTL | "cache," "lookup," "expire" |
| `prismatic_storage_ecto` | Database Storage | Repo, Migration, Changeset | "persist," "query," "migrate" |
| `prismatic_claude` | Session Intelligence | StackFrame, SessionLifecycle | "push," "pop," "checkpoint" |
| `prismatic_web` | User Interface | LiveView, Component, Route | "render," "navigate," "interact" |
| `prismatic_api` | API Gateway | Endpoint, Dispatch, Schema | "discover," "route," "dispatch" |

### Model Isolation in Practice

The same concept modeled differently across contexts:

```elixir
# In prismatic_perimeter: Asset is an attack surface element
defmodule PrismaticPerimeter.Domain.Asset do
  defstruct [
    :id, :type, :value, :risk_score,
    :first_discovered, :last_seen, :confidence,
    :vulnerabilities, :services
  ]
end

# In prismatic_storage_core: Asset is a storable entity
defmodule PrismaticStorageCore.Traits.Storable do
  @callback store(entity :: term()) :: {:ok, term()} | {:error, term()}
  @callback retrieve(id :: term()) :: {:ok, term()} | {:error, :not_found}
  @callback delete(id :: term()) :: :ok | {:error, term()}
end

# In prismatic_agents: Asset is not a concept at all
# Agents have Missions, Capabilities, and Tiers -- different domain
```

This isolation ensures that changes to how `prismatic_perimeter` models assets cannot accidentally break `prismatic_storage_core` or `prismatic_agents`, because they do not share an internal model.

## Context Communication Patterns

### Published Interface

Each bounded context exposes a public API -- its published interface -- through a facade module. Internal implementation details are hidden behind this interface.

```elixir
# prismatic_perimeter's public interface
defmodule PrismaticPerimeter do
  @moduledoc "Public facade for the EASM bounded context."

  @spec discover(String.t()) :: {:ok, AttackSurface.t()} | {:error, term()}
  def discover(domain), do: PrismaticPerimeter.Discovery.execute(domain)

  @spec security_rating(String.t()) :: {:ok, SecurityRating.t()} | {:error, term()}
  def security_rating(domain), do: PrismaticPerimeter.Rating.calculate(domain)

  @spec assess_compliance(String.t(), [atom()]) :: {:ok, Assessment.t()} | {:error, term()}
  def assess_compliance(domain, frameworks), do: PrismaticPerimeter.Compliance.assess(domain, frameworks)
end
```

### Cross-Context Communication via PubSub

Contexts communicate through [PubSub](@/glossary/pubsub.md) events rather than direct function calls, maintaining loose coupling:

```elixir
# prismatic_perimeter publishes an event when a rating changes
defmodule PrismaticPerimeter.Events do
  def publish_rating_change(domain, old_rating, new_rating) do
    Phoenix.PubSub.broadcast(
      PrismaticPubSub,
      "perimeter:ratings",
      {:rating_changed, %{
        domain: domain,
        old_grade: old_rating.grade,
        new_grade: new_rating.grade,
        changed_at: DateTime.utc_now()
      }}
    )
  end
end

# prismatic_web subscribes and updates the dashboard
defmodule PrismaticWeb.PerimeterDashboardLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    Phoenix.PubSub.subscribe(PrismaticPubSub, "perimeter:ratings")
    {:ok, assign(socket, ratings: load_current_ratings())}
  end

  def handle_info({:rating_changed, event}, socket) do
    {:noreply, update(socket, :ratings, &update_rating(&1, event))}
  end
end
```

### Anti-Corruption Layer

When consuming data from external systems (OSINT providers, third-party APIs), the platform uses anti-corruption layers to translate external models into the bounded context's internal model:

| External Source | External Model | Internal Model | Translation |
|----------------|---------------|----------------|-------------|
| [Shodan](@/glossary/shodan.md) | Shodan host record | `PrismaticPerimeter.Domain.Asset` | `ShodanAdapter.to_asset/1` |
| [Censys](@/glossary/censys.md) | Censys certificate | `PrismaticPerimeter.Domain.Certificate` | `CensysAdapter.to_certificate/1` |
| NIS2 regulation | Compliance framework spec | `PrismaticPerimeter.Domain.ComplianceFramework` | `NIS2Adapter.to_framework/1` |

```elixir
# Anti-corruption layer: translate Shodan response to internal model
defmodule PrismaticPerimeter.Adapters.ShodanAdapter do
  @behaviour PrismaticPerimeter.Ports.OsintProvider

  def to_asset(%{"ip_str" => ip, "ports" => ports, "hostnames" => hosts} = raw) do
    %PrismaticPerimeter.Domain.Asset{
      id: generate_asset_id(ip),
      type: :ip_address,
      value: ip,
      services: Enum.map(ports, &to_service/1),
      first_discovered: DateTime.utc_now(),
      confidence: calculate_confidence(raw)
    }
  end
end
```

## Context Mapping Patterns

DDD defines several relationship patterns between bounded contexts:

### Shared Kernel

A small, explicitly shared subset of the domain model that multiple contexts depend on. Changes to the shared kernel require agreement from all consuming contexts.

```
prismatic_storage_core (Shared Kernel)
    |
    +---> prismatic_storage_ets (implements traits)
    |
    +---> prismatic_storage_ecto (implements traits)
    |
    +---> prismatic_storage_meilisearch (implements traits)
    |
    +---> prismatic_storage_kuzudb (implements traits)
```

### Customer-Supplier

One context (supplier) provides data that another (customer) depends on. The supplier prioritizes the customer's needs in its interface design.

```
prismatic_perimeter (Supplier)
    |
    +---> prismatic_web (Customer: needs rating data for dashboard)
    |
    +---> prismatic_api (Customer: needs rating data for REST API)
```

### Separate Ways

Contexts with no integration needs operate independently. In the Prismatic Platform, utility apps like `prismatic_utils` and `prismatic_telemetry` operate largely independently of domain-specific contexts.

## Evolution and Refactoring

Bounded contexts are not fixed at design time -- they evolve as understanding of the domain deepens. The platform has undergone several context splits and merges through its 18 generations of evolution:

| Generation | Context Change | Motivation |
|------------|---------------|------------|
| Gen 3 | Split `prismatic` into `prismatic` + `prismatic_web` | Separate API from UI concerns |
| Gen 7 | Extract `prismatic_storage_core` from `prismatic_storage` | Isolate traits from implementations |
| Gen 12 | Create `prismatic_perimeter` | New EASM domain required dedicated context |
| Gen 15 | Create `prismatic_claude` | Session intelligence needed own domain model |
| Gen 17 | Create `prismatic_api` | Auto-introspecting API warranted dedicated context |

Each split follows a pattern: when a single context starts containing concepts with divergent lifecycles or different teams of stakeholders, it is a signal that two bounded contexts are masquerading as one.

## Process Isolation as Context Enforcement

[Process isolation](@/glossary/process-isolation.md) in the [BEAM](@/glossary/beam.md) virtual machine provides a runtime enforcement mechanism for bounded context boundaries. Each context's processes run in isolation -- a crash in `prismatic_perimeter` cannot corrupt the state of `prismatic_agents`, because they are separate OTP applications with separate supervision trees.

This is stronger than what most programming environments offer. In a typical microservices architecture, context boundaries are enforced by network calls (which can be bypassed with shared databases). In the BEAM, context boundaries are enforced by the VM itself -- processes cannot access each other's memory, and [message passing](@/glossary/message-passing.md) is the only communication mechanism.

## Related Terms

- [Domain-Driven Design](@/glossary/domain-driven-design.md) -- Strategic methodology that defines bounded contexts
- [CQRS](@/glossary/cqrs.md) -- Pattern applied within bounded contexts to separate read and write models
- [Event Sourcing](@/glossary/event-sourcing.md) -- Persistence pattern aligned with domain events crossing context boundaries
- [Message Passing](@/glossary/message-passing.md) -- Communication mechanism between contexts, enforced by BEAM process model
- [PubSub](@/glossary/pubsub.md) -- Event distribution system for loose coupling between contexts
- [Behaviour](@/glossary/behaviour.md) -- Callback-based contracts defining port interfaces at context boundaries
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Anti-corruption layer implementation for external system integration
- [Process Isolation](@/glossary/process-isolation.md) -- BEAM runtime enforcement of context boundaries
- [BEAM](@/glossary/beam.md) -- Virtual machine providing process-level isolation between contexts
- [Ecto](@/glossary/ecto.md) -- Repository pattern implementation within storage contexts
- [Agent](@/glossary/agent.md) -- AIAD agents operating within their respective bounded contexts

## See Also

- [Architecture](@/architecture/_index.md) -- Context boundary design and platform decomposition strategy
- [Apps](@/apps/_index.md) -- Individual bounded context implementations across the umbrella

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)