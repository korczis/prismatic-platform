+++
title = "Outbox Pattern"
weight = 45
[extra]
category = "architecture"
description = "Reliable event publishing through transactional outbox table polling"
related_terms = ["event-sourcing", "ecto", "postgresql", "eventual-consistency", "cqrs", "data-pipeline"]
+++

## Definition

The Outbox Pattern is a distributed systems design pattern that ensures reliable event publishing by writing events to a dedicated outbox table within the same database transaction as the business data change. A separate process -- the outbox publisher -- polls this table and forwards events to downstream consumers, guaranteeing at-least-once delivery without requiring distributed transactions. The pattern solves the fundamental dual-write problem: the impossibility of atomically updating a database and publishing a message to a broker, where either operation can independently fail, leading to state inconsistency between systems.

The pattern was formalized in the context of microservice architectures where services need to communicate state changes reliably without coupling themselves to message broker availability. By treating the database as the single source of truth for both business state and pending events, the outbox pattern converts the distributed consistency problem into a local transaction, which databases solve with well-understood ACID guarantees.

## Overview

In traditional architectures, a service that needs to update its database and notify other services faces an inherent atomicity problem. If the service updates the database first and then publishes an event, the event publish can fail after the database commit, leaving downstream systems unaware of the change. Conversely, if the event is published first, the database update may fail, causing downstream systems to process an event for a change that never occurred. Two-phase commit (2PC) protocols solve this theoretically but introduce significant latency, availability concerns, and operational complexity.

The Outbox Pattern sidesteps 2PC entirely by decomposing the publish operation into two steps: (1) write the event to the outbox table within the same transaction as the business data, and (2) asynchronously read uncommitted events from the outbox table and forward them to the message infrastructure. Because both the data change and the event write share a single database transaction, they either both commit or both roll back. The outbox publisher then provides at-least-once delivery semantics, with consumers implementing idempotent processing to handle potential duplicates.

This two-phase approach trades the complexity of distributed transactions for the manageable complexity of idempotent consumers and at-least-once delivery -- a tradeoff that most distributed systems practitioners consider highly favorable, since idempotency is a well-understood pattern with clear implementation strategies.

## Technical Details

### Outbox Table Schema

The outbox table stores events with sufficient metadata for reliable delivery and idempotent processing:

```sql
CREATE TABLE outbox_events (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  aggregate_type VARCHAR(255) NOT NULL,
  aggregate_id   VARCHAR(255) NOT NULL,
  event_type    VARCHAR(255) NOT NULL,
  payload       JSONB NOT NULL,
  metadata      JSONB DEFAULT '{}',
  created_at    TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  published_at  TIMESTAMP WITH TIME ZONE,
  retry_count   INTEGER DEFAULT 0,
  max_retries   INTEGER DEFAULT 5,
  status        VARCHAR(20) DEFAULT 'pending'
);

CREATE INDEX idx_outbox_pending ON outbox_events (status, created_at)
  WHERE status = 'pending';
CREATE INDEX idx_outbox_aggregate ON outbox_events (aggregate_type, aggregate_id);
```

### Transactional Write

The business operation and event creation execute within a single database transaction:

```elixir
defmodule PrismaticPerimeter.AssetDiscovery do
  alias Ecto.Multi
  alias PrismaticStorage.Repo
  alias PrismaticPerimeter.{Asset, OutboxEvent}

  @spec record_discovery(map()) :: {:ok, map()} | {:error, term()}
  def record_discovery(asset_params) do
    Multi.new()
    |> Multi.insert(:asset, Asset.changeset(%Asset{}, asset_params))
    |> Multi.insert(:outbox_event, fn %{asset: asset} ->
      OutboxEvent.changeset(%OutboxEvent{}, %{
        aggregate_type: "asset",
        aggregate_id: asset.id,
        event_type: "asset.discovered",
        payload: %{
          domain: asset.domain,
          ip_addresses: asset.ip_addresses,
          discovery_source: asset.discovery_source,
          discovered_at: DateTime.utc_now()
        },
        metadata: %{
          correlation_id: Ecto.UUID.generate(),
          causation_id: nil,
          schema_version: "1.0"
        }
      })
    end)
    |> Repo.transaction()
  end
end
```

### Outbox Publisher

The publisher polls the outbox table and forwards events to downstream consumers:

```elixir
defmodule PrismaticPerimeter.OutboxPublisher do
  use GenServer

  require Logger

  @poll_interval :timer.seconds(1)
  @batch_size 100

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    schedule_poll()
    {:ok, %{topic: Keyword.get(opts, :topic, "perimeter:events")}}
  end

  @impl true
  def handle_info(:poll, state) do
    case fetch_pending_events(@batch_size) do
      [] ->
        :ok

      events ->
        Enum.each(events, fn event ->
          case publish_event(event, state.topic) do
            :ok ->
              mark_published(event.id)

            {:error, reason} ->
              Logger.warning("Outbox publish failed",
                event_id: event.id,
                reason: inspect(reason)
              )
              increment_retry(event.id)
          end
        end)
    end

    schedule_poll()
    {:noreply, state}
  end

  defp fetch_pending_events(limit) do
    import Ecto.Query

    PrismaticStorage.Repo.all(
      from(e in "outbox_events",
        where: e.status == "pending" and e.retry_count < e.max_retries,
        order_by: [asc: e.created_at],
        limit: ^limit,
        lock: "FOR UPDATE SKIP LOCKED"
      )
    )
  end

  defp publish_event(event, topic) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:outbox_event, event.event_type, event.payload, event.metadata}
    )
  end

  defp mark_published(event_id) do
    import Ecto.Query

    PrismaticStorage.Repo.update_all(
      from(e in "outbox_events", where: e.id == ^event_id),
      set: [status: "published", published_at: DateTime.utc_now()]
    )
  end

  defp increment_retry(event_id) do
    import Ecto.Query

    PrismaticStorage.Repo.update_all(
      from(e in "outbox_events", where: e.id == ^event_id),
      inc: [retry_count: 1]
    )
  end

  defp schedule_poll do
    Process.send_after(self(), :poll, @poll_interval)
  end
end
```

### Consumer Idempotency

Consumers track processed event IDs to handle at-least-once delivery duplicates:

```elixir
defmodule PrismaticPerimeter.SecurityRatingConsumer do
  use GenServer

  @spec handle_event(map()) :: :ok | :duplicate
  def handle_event(%{metadata: %{correlation_id: correlation_id}} = event) do
    case already_processed?(correlation_id) do
      true ->
        :duplicate

      false ->
        process_event(event)
        mark_processed(correlation_id)
        :ok
    end
  end

  defp already_processed?(correlation_id) do
    PrismaticStorage.Repo.exists?(
      from(p in "processed_events", where: p.correlation_id == ^correlation_id)
    )
  end
end
```

## Implementation in Prismatic Platform

The Prismatic Platform leverages the Outbox Pattern through Ecto and PostgreSQL for reliable cross-application event propagation across its umbrella applications. The pattern is central to several subsystems:

**Perimeter Asset Discovery**: When the EASM scanner discovers new assets, it writes both the asset record and a discovery event to the outbox within a single `Ecto.Multi` transaction. The outbox publisher distributes events via PubSub to the security rating engine, compliance assessor, and vulnerability scanner.

**Agent Coordination**: Agent state transitions (activation, deactivation, error recovery) are recorded as outbox events, ensuring that monitoring dashboards and the Quality Floor Guardian receive reliable notification of agent lifecycle changes.

**Quality Gate Results**: Quality gate pass/fail results are written to the outbox, enabling the Quality DNA system to update cross-session state and the SEADF evolution framework to track quality trends.

The platform uses PostgreSQL's `FOR UPDATE SKIP LOCKED` clause in the publisher's polling query, enabling multiple publisher instances to operate concurrently without contention -- each instance claims a disjoint batch of pending events, providing horizontal scalability for high-throughput event processing.

## Comparison with Alternatives

| Approach | Consistency | Complexity | Availability | Ordering |
|----------|-------------|-----------|--------------|----------|
| **Outbox Pattern** | At-least-once, local ACID | Moderate (idempotent consumers) | High (no external deps for write) | Per-aggregate ordering via table |
| **Two-Phase Commit** | Exactly-once | High (coordinator required) | Low (blocking protocol) | Strong global ordering |
| **Event Sourcing** | Event store is source of truth | High (full event replay) | High (append-only) | Strong per-aggregate |
| **Change Data Capture** | At-least-once from WAL | Low (infrastructure handles) | Medium (depends on CDC tool) | WAL ordering |
| **Saga Pattern** | Eventual (compensating actions) | High (compensation logic) | High (decoupled steps) | No guaranteed ordering |
| **Direct Message Publish** | Best-effort, dual-write risk | Low | Medium (broker dependency) | Broker-dependent |

Change Data Capture (CDC) using tools like Debezium is the closest alternative, reading events directly from the database's write-ahead log. While CDC avoids the outbox table entirely, it requires additional infrastructure (Kafka Connect, Debezium) and provides less control over event schema and metadata.

## Best Practices

**Schema Versioning**: Include a schema version field in event metadata. When event structures evolve, consumers can detect version mismatches and apply appropriate deserialization logic without breaking existing processing.

**Bounded Retry**: Set maximum retry counts and implement dead-letter handling for events that exceed retry limits. Unbounded retries can mask permanent failures and consume publisher resources indefinitely.

**Correlation and Causation IDs**: Include both correlation IDs (tying related events across services) and causation IDs (identifying the event that caused this event) for distributed tracing and debugging.

**Outbox Table Maintenance**: Archive or delete published events periodically. Without maintenance, the outbox table grows indefinitely, degrading polling query performance. A background job that removes events older than the retention window prevents unbounded growth.

**Monitoring Publisher Lag**: Track the age of the oldest pending event as a key metric. Growing lag indicates publisher throughput is insufficient or downstream consumers are causing backpressure.

**Idempotency Keys**: Use deterministic idempotency keys (aggregate ID + sequence number, or content hashes) rather than random UUIDs for events that may be regenerated during recovery scenarios.

## Use Cases

**Microservice State Synchronization**: Services that need to keep their local state synchronized with changes in other services. The outbox ensures that state change notifications are reliably delivered even during service outages, network partitions, or message broker failures.

**Audit Trail Generation**: Compliance-sensitive operations that require a complete, tamper-evident record of all state changes. The outbox table serves as both the event source and a durable audit log until events are archived.

**Event-Driven Aggregation**: Systems that compute derived state (dashboards, reports, search indexes) from streams of events. The outbox guarantees that no source event is lost, ensuring aggregates remain consistent with source data.

**Cross-Boundary Notifications**: Umbrella applications that need to notify other applications of state changes without introducing runtime coupling. The outbox + PubSub combination provides reliable notification while keeping applications independently deployable.

**CQRS Write-Side Events**: Command-Query Responsibility Segregation architectures where the write side needs to publish events for the read side to consume. The outbox ensures every write-side command that commits also produces a corresponding event.

## Related Concepts

- [Event Sourcing](@/glossary/event-sourcing.md) - Event-centric architecture that the outbox pattern supports
- [Ecto](@/glossary/ecto.md) - Database toolkit managing outbox table transactions
- [PostgreSQL](@/glossary/postgresql.md) - Primary database hosting outbox tables with `FOR UPDATE SKIP LOCKED`
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model achieved through outbox event propagation
- [CQRS](@/glossary/cqrs.md) - Command-query separation where outbox publishes command-side events
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Complementary pattern for publisher failure handling
- [Idempotency](@/glossary/idempotency.md) - Consumer property required for at-least-once delivery safety
- [PubSub](@/glossary/pubsub.md) - Distribution mechanism for outbox events within the platform

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)