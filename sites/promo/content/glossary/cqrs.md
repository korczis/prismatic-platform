+++
title = "CQRS"
weight = 26
[extra]
category = "architecture"
description = "Command Query Responsibility Segregation separates read and write models for scalability"
related_terms = ["event-sourcing", "domain-driven-design", "eventual-consistency", "rest-api", "ecto", "bounded-context", "adapter-pattern", "data-pipeline", "stream-processing"]
+++

## Definition

Command Query Responsibility Segregation (CQRS) is an architectural pattern that separates the data model used for writing (commands) from the model used for reading (queries). This separation allows each side to be independently optimized, scaled, and evolved. Commands mutate state through validated operations while queries retrieve denormalized, read-optimized projections. The pattern was named by Greg Young, building on Bertrand Meyer's Command-Query Separation (CQS) principle, and elevates a method-level guideline ("a method should either change state or return a result, never both") into a system-level architecture where the write model and the read model are entirely separate data structures, potentially stored in different databases with different schemas.

The motivation for CQRS arises from a fundamental tension in traditional CRUD architectures: the data model that is optimal for enforcing business rules during writes is rarely the model that is optimal for serving complex queries. A normalized relational schema with referential integrity constraints is excellent for maintaining consistency during writes but requires expensive joins for reads. Conversely, a denormalized view optimized for dashboard queries would be a nightmare to keep consistent during writes. CQRS resolves this tension by accepting that these are two different problems requiring two different solutions.

The Prismatic Platform applies CQRS principles across its architecture. Write operations flow through validated command paths with full quality gate enforcement, while read-optimized views are served from [ETS](@/glossary/ets.md) caches and Meilisearch indices. The Prismatic API auto-discovers facade functions and routes GET requests to query paths and POST requests to command paths, embodying CQRS at the HTTP layer. The platform's multi-adapter storage layer -- spanning [PostgreSQL](@/glossary/postgresql.md), ETS, Redis, Meilisearch, and KuzuDB -- is itself a manifestation of CQRS, with each storage backend optimized for its specific read or write role.

## Command Side (Write Model)

### Command Validation and Processing

Commands represent intentions to change state. Before a command mutates any data, it must pass through validation that enforces business invariants, authorization rules, and quality constraints.

```elixir
defmodule PrismaticPerimeter.Commands.AssessSecurityRating do
  @moduledoc "Command to assess security rating for a domain."

  defstruct [:domain, :requested_by, :assessment_type, :options]

  @spec execute(t()) :: {:ok, SecurityRating.t()} | {:error, term()}
  def execute(%__MODULE__{} = command) do
    with :ok <- validate_domain(command.domain),
         :ok <- authorize(command.requested_by, :assess_rating),
         {:ok, surface} <- discover_attack_surface(command.domain),
         {:ok, rating} <- calculate_rating(surface, command.options),
         {:ok, _audit} <- record_audit_trail(command, rating) do
      {:ok, rating}
    end
  end

  defp validate_domain(domain) do
    if valid_domain?(domain), do: :ok, else: {:error, :invalid_domain}
  end

  defp authorize(user, action) do
    if PrismaticAuth.authorized?(user, action), do: :ok, else: {:error, :unauthorized}
  end
end
```

### Write Model Characteristics

| Property | Description |
|----------|-------------|
| **Normalized schema** | Third normal form for data integrity |
| **Referential integrity** | Foreign keys enforce relationship constraints |
| **Serializable transactions** | Strong consistency via [PostgreSQL](@/glossary/postgresql.md) |
| **Validation-heavy** | Business rules checked before every mutation |
| **Audit trail** | Every write produces an audit event |
| **Low read optimization** | Not designed for complex queries |

## Query Side (Read Model)

### Read-Optimized Projections

Queries are served from denormalized projections optimized for specific access patterns. Each projection maintains its own data structure, potentially in a different storage backend.

```elixir
defmodule PrismaticPerimeter.Projections.DashboardView do
  @moduledoc "Read-optimized projection for the Perimeter dashboard."

  def get_dashboard_data(organization_id) do
    %{
      summary: get_cached_summary(organization_id),
      recent_ratings: get_recent_ratings(organization_id, limit: 10),
      compliance_status: get_compliance_overview(organization_id),
      risk_distribution: get_risk_distribution(organization_id)
    }
  end

  defp get_cached_summary(org_id) do
    PrismaticStorage.ETS.get_or_compute(
      {:dashboard_summary, org_id},
      fn -> compute_summary(org_id) end,
      ttl: :timer.minutes(5)
    )
  end
end
```

### Projection Storage Backends

| Projection | Storage Backend | Optimization | Staleness |
|------------|----------------|--------------|-----------|
| Dashboard metrics | ETS | Sub-millisecond reads | 5 minutes |
| Full-text search | Meilisearch | Relevance ranking | Seconds |
| Knowledge graph queries | KuzuDB | Relationship traversal | Minutes |
| Time-series analytics | [TimescaleDB](@/glossary/timescaledb.md) | Continuous aggregates | Real-time |
| Session state | [Redis](@/glossary/redis.md) | Shared across nodes | Immediate |

## Synchronization Between Models

The critical challenge in CQRS is keeping the read models synchronized with the write model. The Prismatic Platform uses event-driven synchronization where write operations produce events that trigger read model updates.

```
Write Model (PostgreSQL)
    |
    | [Events emitted on write]
    |
    v
Event Bus (PubSub / Broadway)
    |
    +-----> ETS Projection (invalidate + recompute)
    |
    +-----> Meilisearch Projection (index document)
    |
    +-----> KuzuDB Projection (update graph)
    |
    +-----> TimescaleDB Projection (append metric)
```

### Consistency Between Models

The read models are [eventually consistent](@/glossary/eventual-consistency.md) with the write model. After a write completes, there is a brief window where the read models reflect the previous state. The platform manages this through several strategies:

| Strategy | Description | When Used |
|----------|-------------|-----------|
| **Read-your-writes** | After a command, redirect reads to write model | User-facing mutations |
| **Polling** | Periodically refresh read model from write model | Background dashboards |
| **Event-driven** | Update read model when event received | Real-time projections |
| **Cache invalidation** | Delete stale cache entry, lazily recompute on next read | General caching |

```elixir
# Event-driven projection update
defmodule PrismaticPerimeter.Projections.EventHandler do
  use Broadway

  def handle_message(_, %{data: event}, _) do
    case event.type do
      :security_rating_calculated ->
        update_ets_dashboard(event)
        update_meilisearch_index(event)
        update_kuzudb_graph(event)

      :compliance_assessed ->
        update_compliance_projection(event)
    end
  end
end
```

## CQRS at the HTTP Layer

The [Prismatic API](@/glossary/rest-api.md) embodies CQRS at the HTTP level. The auto-introspecting API gateway maps HTTP methods to the appropriate side of the CQRS boundary:

| HTTP Method | CQRS Side | Behavior |
|-------------|-----------|----------|
| `GET` | Query | Read from projection, never mutates |
| `POST` | Command | Validates and executes command |
| `PUT/PATCH` | Command | Updates through validated command path |
| `DELETE` | Command | Soft-delete through command validation |

```elixir
# API router reflecting CQRS
scope "/api/v1", PrismaticApi do
  # Query paths - served from read models
  get "/perimeter/ratings/:domain", PerimeterController, :get_rating
  get "/perimeter/dashboard", PerimeterController, :dashboard
  get "/perimeter/compliance/:domain", PerimeterController, :compliance

  # Command paths - validated and processed
  post "/perimeter/assess", PerimeterController, :assess
  post "/perimeter/scan", PerimeterController, :scan
end
```

## Benefits for Complex Domains

CQRS provides particular value for the Prismatic Platform's [domain-driven design](@/glossary/domain-driven-design.md) architecture:

| Benefit | Description | Platform Example |
|---------|-------------|-----------------|
| **Independent scaling** | Read and write workloads scale separately | Read-heavy dashboards vs. batch-write scans |
| **Optimized storage** | Each side uses the best storage backend | PostgreSQL writes, ETS reads |
| **Schema independence** | Read models can restructure without affecting writes | Dashboard redesign without migration |
| **Multiple projections** | Same data projected into multiple optimized views | Dashboard + Search + Graph + Analytics |
| **[Bounded context](@/glossary/bounded-context.md) clarity** | Clear separation of command and query responsibilities | Each umbrella app has distinct command/query modules |

## Trade-offs and Complexity

| Challenge | Mitigation |
|-----------|------------|
| **Eventual consistency** | Read-your-writes for critical paths; TTL-based caching elsewhere |
| **Increased codebase** | Code generation for projections; [adapter pattern](@/glossary/adapter-pattern.md) for storage backends |
| **Event ordering** | Monotonic event IDs; [Broadway](@/glossary/broadway.md) for ordered processing |
| **Projection failure** | Projections are disposable; replay from [event source](@/glossary/event-sourcing.md) to rebuild |
| **Debugging complexity** | Correlation IDs across command and query paths; distributed tracing |

## When to Apply CQRS

CQRS adds complexity and should be applied selectively. The Prismatic Platform applies CQRS within [bounded contexts](@/glossary/bounded-context.md) that meet specific criteria:

| Criterion | CQRS Justified | Simple CRUD Sufficient |
|-----------|---------------|----------------------|
| Read/write ratio | Heavily skewed (100:1 or more) | Balanced |
| Query complexity | Multiple join patterns, aggregations | Simple lookups |
| Scale requirements | Independent read/write scaling needed | Uniform scaling |
| Audit requirements | Complete history and temporal queries | Current state only |
| Storage diversity | Multiple backends beneficial | Single database adequate |

## Best Practices

**Apply Selectively**: CQRS adds complexity and should only be applied within bounded contexts where read/write patterns are heavily skewed (100:1 or more), query complexity justifies separate models, or independent scaling is required.

**Use Event-Driven Synchronization**: Keep read models synchronized through events rather than polling. Broadway pipelines provide ordered, concurrent event processing for updating projections.

**Accept Eventual Consistency**: Design user interfaces to handle brief staleness windows between write confirmation and read model update. Use read-your-writes consistency for critical user-facing mutations.

**Make Projections Disposable**: Read model projections should be rebuildable from the event log or write model at any time. This enables schema changes, new projection types, and recovery from corruption without data loss.

## Use Cases

- **Security Dashboards**: Read-heavy dashboard views served from ETS caches while security assessments write through validated command paths to PostgreSQL
- **Full-Text Search**: Meilisearch indices maintained as eventually consistent projections from the write model for fast relevance-ranked search
- **Graph Analytics**: KuzuDB graph projections built from relational data for relationship traversal and path analysis queries
- **Time-Series Analytics**: TimescaleDB continuous aggregates providing pre-computed trend data for historical analysis dashboards
- **API Gateway**: Auto-introspecting REST API mapping GET requests to read models and POST requests to command paths

## Related Concepts

- [Event Sourcing](@/glossary/event-sourcing.md) -- Natural companion pattern providing the event log that feeds projections
- [Domain-Driven Design](@/glossary/domain-driven-design.md) -- Strategic design approach that motivates CQRS boundaries
- [Bounded Context](@/glossary/bounded-context.md) -- Scope within which CQRS separation is applied
- [Eventual Consistency](@/glossary/eventual-consistency.md) -- Consistency model between write model and read projections
- [REST API](@/glossary/rest-api.md) -- HTTP interface reflecting command/query separation
- [Ecto](@/glossary/ecto.md) -- Elixir database layer powering the write model
- [Adapter Pattern](@/glossary/adapter-pattern.md) -- Storage adapter abstraction for multiple read model backends
- [Stream Processing](@/glossary/stream-processing.md) -- Pipeline processing connecting write events to read projections
- [Data Pipeline](@/glossary/data-pipeline.md) -- Infrastructure moving events from write to read side
- [Broadway](@/glossary/broadway.md) -- Elixir library for ordered, concurrent event processing
- [PostgreSQL](@/glossary/postgresql.md) -- Write-side storage with strong consistency guarantees
- [Redis](@/glossary/redis.md) -- Read-side shared cache for session state and shared projections

## See Also

- [Architecture](@/architecture/_index.md) -- Platform design patterns and CQRS implementation
- [Apps](@/apps/_index.md) -- Umbrella application structure reflecting CQRS boundaries

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)