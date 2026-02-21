+++
title = "GenStage"
weight = 27
[extra]
category = "otp"
description = "Elixir library for building data processing pipelines with built-in backpressure, enabling producers, consumers, and producer-consumers to exchange events at sustainable rates."
related_terms = ["otp", "genserver", "supervision-tree", "seadf", "broadway"]
+++

## Definition

GenStage is an Elixir library that provides a framework for building data processing pipelines with built-in demand-driven [backpressure](@/glossary/backpressure.md). It defines three fundamental roles -- producers (emit events), consumers (absorb events), and producer-consumers (both receive and emit events) -- that connect into directed acyclic graphs where data flows from producers to consumers at a rate the consumers can sustain. GenStage was created by Jose Valim and the Elixir core team as the foundation for all data-intensive processing in the Elixir ecosystem.

The key innovation of GenStage is its demand model: consumers tell producers how many events they can handle, and producers never emit more events than the total demand from their subscribers. This inverted flow control eliminates buffer overflow and memory exhaustion issues common in naive pipeline architectures where producers push data regardless of consumer capacity. The demand propagates backwards through the pipeline -- if a downstream consumer slows down, its reduced demand automatically throttles all upstream stages.

GenStage builds on the [GenServer](@/glossary/genserver.md) [behaviour](@/glossary/behaviour.md), meaning every stage is a supervised [BEAM](@/glossary/beam.md) process with all the fault isolation, monitoring, and hot code reloading properties that entails. A crashed stage is automatically restarted by its [supervisor](@/glossary/supervisor.md), and the demand-driven subscription model ensures that restarted stages re-integrate into the pipeline without message loss or duplication (depending on acknowledgment configuration).

## The Producer-Consumer Model

GenStage's three roles define how data flows through a pipeline:

### Role Definitions

| Role | Behaviour | Description |
|------|-----------|-------------|
| **Producer** | `GenStage` with `type: :producer` | Emits events to subscribed consumers. Buffers events until demand arrives. |
| **Consumer** | `GenStage` with `type: :consumer` | Subscribes to producers, requests demand, processes received events. Terminal stage. |
| **Producer-Consumer** | `GenStage` with `type: :producer_consumer` | Subscribes to upstream producers, transforms events, re-emits to downstream consumers. |

### Data Flow

```
Producer       Producer-Consumer       Consumer
(data source)  (transformation)        (data sink)
    |                |                      |
    |  <-- demand -- |  <-- demand -------- |
    |                |                      |
    |  -- events --> |  -- events -------> |
    |                |                      |
```

The demand flows backwards (consumer to producer), while events flow forwards (producer to consumer). This bidirectional flow is what makes backpressure automatic and pervasive.

## Implementing GenStage Pipelines

### Producer

A producer generates events and buffers them until consumers request them:

```elixir
defmodule PrismaticPerimeter.Scanner.Producer do
  use GenStage

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    {:producer, %{queue: :queue.new(), pending_demand: 0}}
  end

  @impl true
  def handle_demand(demand, state) when demand > 0 do
    # Consumers are requesting events -- fulfill from buffer or store demand
    {events, new_state} = take_events(demand + state.pending_demand, state)
    {:noreply, events, new_state}
  end

  @impl true
  def handle_cast({:enqueue, scan_target}, state) do
    # External data arrives -- buffer it and dispatch if demand exists
    new_queue = :queue.in(scan_target, state.queue)
    {events, new_state} = take_events(state.pending_demand, %{state | queue: new_queue})
    {:noreply, events, new_state}
  end

  defp take_events(demand, state) do
    {events, remaining_queue} = dequeue_up_to(demand, state.queue)
    remaining_demand = demand - length(events)
    {events, %{state | queue: remaining_queue, pending_demand: remaining_demand}}
  end
end
```

### Producer-Consumer

A producer-consumer receives events from upstream, transforms them, and emits results downstream:

```elixir
defmodule PrismaticPerimeter.Scanner.Enricher do
  use GenStage

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    {:producer_consumer, %{}, subscribe_to: [{PrismaticPerimeter.Scanner.Producer, max_demand: 10}]}
  end

  @impl true
  def handle_events(scan_targets, _from, state) do
    enriched =
      scan_targets
      |> Enum.map(&enrich_target/1)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, result} -> result end)

    {:noreply, enriched, state}
  end

  defp enrich_target(target) do
    with {:ok, dns} <- resolve_dns(target),
         {:ok, geo} <- geolocate(target),
         {:ok, whois} <- whois_lookup(target) do
      {:ok, Map.merge(target, %{dns: dns, geo: geo, whois: whois})}
    end
  end
end
```

### Consumer

A consumer is the terminal stage that processes events without re-emitting:

```elixir
defmodule PrismaticPerimeter.Scanner.Writer do
  use GenStage

  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    {:consumer, %{},
     subscribe_to: [{PrismaticPerimeter.Scanner.Enricher, max_demand: 20, min_demand: 5}]}
  end

  @impl true
  def handle_events(enriched_targets, _from, state) do
    # Bulk write to storage
    PrismaticPerimeter.Storage.bulk_upsert(enriched_targets)

    # Broadcast discovery events for real-time dashboard updates
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "perimeter:updates",
      {:assets_discovered, length(enriched_targets)}
    )

    {:noreply, [], state}
  end
end
```

## Demand and Backpressure Mechanics

The demand model is GenStage's core mechanism. Understanding it is essential for tuning pipeline performance:

| Parameter | Description | Tuning Guidance |
|-----------|-------------|-----------------|
| **max_demand** | Maximum events requested per demand batch | Higher = more throughput, lower = more even distribution |
| **min_demand** | Threshold below which new demand is requested | Set to ~50-75% of max_demand for smooth flow |
| **buffer_size** | Producer event buffer capacity | Default 10,000; increase for bursty sources |
| **buffer_keep** | Which events to keep when buffer overflows | `:first` (default) or `:last` |

```elixir
# Demand flow example:
# Consumer requests max_demand=20 events
# Producer emits 20 events
# Consumer processes events, count drops below min_demand=10
# Consumer automatically requests more events to refill up to max_demand
```

When a consumer subscribes to a producer, it sends an initial demand of `max_demand` events. As the consumer processes events and the buffered count drops below `min_demand`, it automatically sends additional demand. This creates a self-regulating flow where the consumer always has between `min_demand` and `max_demand` events in its buffer.

## Dispatcher Strategies

Dispatchers determine how a producer distributes events among multiple consumers:

| Dispatcher | Strategy | Use Case |
|------------|----------|----------|
| **DemandDispatcher** | Round-robin based on consumer demand | Default; balances load across consumers |
| **BroadcastDispatcher** | Send every event to every consumer | Fan-out patterns, event logging |
| **PartitionDispatcher** | Route events to specific consumers by key | Ordered processing per partition key |

```elixir
# Partition dispatcher: route by domain for ordered processing
defmodule DomainProducer do
  use GenStage

  def init(_) do
    {:producer, %{},
     dispatcher: {
       GenStage.PartitionDispatcher,
       partitions: 0..7,
       hash: fn event -> {event, :erlang.phash2(event.domain, 8)} end
     }}
  end
end
```

The PartitionDispatcher is particularly important for scenarios where events related to the same entity must be processed in order. By partitioning on the entity key (e.g., domain name), all events for a given domain are routed to the same consumer, guaranteeing processing order.

## GenStage vs Broadway

GenStage and [Broadway](@/glossary/broadway.md) serve different levels of abstraction:

| Aspect | GenStage | Broadway |
|--------|----------|---------|
| **Abstraction Level** | Low-level building blocks | High-level declarative pipelines |
| **Batching** | Manual implementation | Built-in automatic batching |
| **Acknowledgment** | Manual implementation | Built-in acknowledgment system |
| **Rate Limiting** | Manual implementation | Built-in rate limiting |
| **Graceful Shutdown** | Manual drain logic | Automatic drain on shutdown |
| **Configuration** | Programmatic subscription | Declarative DSL |
| **Use Case** | Custom pipeline topologies | Standard ingestion pipelines |

For most data processing needs, Broadway is the preferred choice. GenStage is used directly when the pipeline topology does not fit Broadway's three-stage model, or when fine-grained control over demand, dispatching, and subscription management is needed.

## Implementation in Prismatic Platform

The Prismatic Platform uses GenStage patterns in the [SEADF](@/glossary/seadf.md) pipeline for processing intelligence data, quality scan results, and agent telemetry streams. The scanner subsystem collects raw data (producer), normalizes and enriches it (producer-consumer stages), and delivers structured output to storage and analysis consumers.

GenStage also forms the foundation for all [Broadway](@/glossary/broadway.md) pipelines in the platform, including the Perimeter EASM asset discovery pipeline and the OSINT feed ingestion system.

## Supervision and Fault Recovery

GenStage pipelines are typically organized under a dedicated [supervisor](@/glossary/supervisor.md) that manages the lifecycle of all stages:

```elixir
defmodule PrismaticPerimeter.Scanner.Supervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {PrismaticPerimeter.Scanner.Producer, []},
      {PrismaticPerimeter.Scanner.Enricher, []},
      {PrismaticPerimeter.Scanner.Writer, []}
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

The `:rest_for_one` strategy ensures that if a producer crashes, all downstream stages are restarted as well, preventing stale subscriptions. When stages restart, they re-subscribe to their upstream producers and begin requesting demand again, automatically re-establishing the pipeline.

## Related Terms

- [Broadway](@/glossary/broadway.md) - High-level pipeline framework built on GenStage
- [Backpressure](@/glossary/backpressure.md) - Demand-driven flow control mechanism
- [GenServer](@/glossary/genserver.md) - Underlying process behavior for each stage
- [OTP](@/glossary/otp.md) - GenStage builds on OTP behaviors and supervision
- [Supervisor](@/glossary/supervisor.md) - Manages GenStage pipeline lifecycle
- [Supervision Tree](@/glossary/supervision-tree.md) - Hierarchical management of pipeline stages
- [BEAM](@/glossary/beam.md) - Virtual machine running GenStage processes
- [SEADF](@/glossary/seadf.md) - Platform framework using GenStage patterns
- [Stream Processing](@/glossary/stream-processing.md) - Real-time data processing paradigm
- [Data Pipeline](@/glossary/data-pipeline.md) - General pipeline architecture pattern
- [Behaviour](@/glossary/behaviour.md) - Interface specification GenStage implements
- [Message Passing](@/glossary/message-passing.md) - Inter-process communication underlying GenStage

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Reliability through supervised stages
- [Process Isolation](@/glossary/process-isolation.md) - Per-stage crash containment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)