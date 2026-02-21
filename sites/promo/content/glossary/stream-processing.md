+++
title = "Stream Processing"
weight = 39
[extra]
category = "architecture"
description = "Continuous processing of data records as they arrive rather than in accumulated batches"
related_terms = ["data-pipeline", "broadway", "genstage", "event-sourcing", "backpressure", "etl", "liveview", "pubsub"]
+++

## Definition

Stream processing is a data processing paradigm in which records are processed continuously and incrementally as they arrive, rather than being accumulated into finite batches for periodic processing. A stream processing system ingests an unbounded sequence of events, applies transformations, aggregations, or analyses to each event (or small groups of events), and produces results with minimal latency. The fundamental distinction from batch processing is temporal: batch systems process data at rest, while stream systems process data in motion.

Stream processing systems must address several challenges that do not arise in batch processing. Events may arrive out of order due to network delays or distributed clock skew, requiring windowing strategies and watermark mechanisms to determine when a time-based aggregation is complete. Processing must handle failures gracefully without losing or duplicating events, demanding exactly-once or at-least-once delivery guarantees. And throughput must be managed dynamically through backpressure mechanisms that slow producers when consumers cannot keep pace, preventing memory exhaustion and cascading failures.

The BEAM virtual machine and the Elixir ecosystem provide a uniquely strong foundation for stream processing. The lightweight process model (millions of concurrent processes with microsecond scheduling), built-in distribution, and fault-tolerant supervision trees address many stream processing challenges at the runtime level. Libraries like [GenStage](@/glossary/genstage.md) and [Broadway](@/glossary/broadway.md) build on this foundation to provide demand-driven, backpressure-aware stream processing with production-grade reliability.

## Batch vs Stream Processing

Understanding the tradeoffs between batch and stream processing is essential for choosing the right approach for a given workload.

| Dimension | Batch Processing | Stream Processing |
|-----------|-----------------|-------------------|
| **Input** | Bounded dataset (finite) | Unbounded event stream (infinite) |
| **Latency** | Minutes to hours | Milliseconds to seconds |
| **Completeness** | All data available before processing | Data arrives continuously, may be late |
| **State** | Recomputed per batch | Maintained incrementally |
| **Fault recovery** | Reprocess entire batch | Checkpoint and resume from offset |
| **Throughput** | Optimized for total volume | Optimized for per-event speed |
| **Ordering** | Guaranteed (data is sorted) | Must be managed (watermarks, windows) |
| **Resource usage** | Bursty (peaks during batch runs) | Steady (continuous processing) |

Modern architectures, including the Prismatic Platform, often combine both: stream processing handles real-time intelligence feeds and security monitoring, while batch processing handles periodic bulk analyses like comprehensive asset inventory reconciliation and historical trend computation.

## Windowing Strategies

Windowing partitions an unbounded stream into finite chunks for aggregation. The choice of windowing strategy determines how events are grouped and when results are emitted.

### Tumbling Windows

Tumbling (or fixed) windows divide the stream into non-overlapping, fixed-size time intervals. Each event belongs to exactly one window.

```
Time:     |--W1--|--W2--|--W3--|--W4--|
Events:   * * *  | * *  | * * *| *   |
Output:       3      2      3     1
```

Use case: Computing per-minute event counts for security monitoring dashboards.

### Sliding Windows

Sliding windows overlap, defined by a window size and a slide interval. An event may belong to multiple windows simultaneously.

```
Window size: 10min, Slide: 5min
Time:     |----W1----|
               |----W2----|
                    |----W3----|
```

Use case: Calculating rolling averages for security rating trends with smooth transitions.

### Session Windows

Session windows are data-driven, grouping events that are close together in time with gaps defining session boundaries. Window size is variable, determined by the data itself.

```
Events:   ** * *      *** **         *  * *
Sessions: |--S1--|    |--S2--|      |--S3--|
          (gap)       (gap)         (gap)
```

Use case: Grouping related OSINT findings from a single reconnaissance session against a target domain.

### Window Summary

| Window Type | Size | Overlap | Trigger | Best For |
|-------------|------|---------|---------|----------|
| Tumbling | Fixed | None | Time boundary | Regular aggregations |
| Sliding | Fixed | Yes (by slide) | Slide interval | Smooth trending |
| Session | Variable | None | Gap timeout | Activity-based grouping |
| Global | Unbounded | N/A | Watermark/trigger | Full-stream aggregation |

## Watermarks and Late Data

In distributed systems, events may arrive after the window to which they logically belong has already been processed. Watermarks provide a mechanism for reasoning about event-time completeness.

A watermark is a monotonically advancing timestamp that asserts: "all events with timestamps before this value have been observed." When a watermark advances past a window's end time, the system can safely emit results for that window.

```
Event time:    |---Window---|
Processing:    * * * [watermark advances past window end] * (late event)
                     ^-- emit window results here
                                                          ^-- handle as late data
```

Late data handling strategies include:

| Strategy | Description | Tradeoff |
|----------|-------------|----------|
| **Drop** | Discard late events | Simple, may lose data |
| **Recompute** | Re-emit corrected window results | Accurate, downstream complexity |
| **Side output** | Route late data to separate stream | Flexible, requires dual processing |
| **Allowed lateness** | Accept late events within a grace period | Balanced, bounded delay |

In the Prismatic Platform, the allowed lateness strategy is preferred for OSINT data streams, where API responses from providers like [Shodan](@/glossary/shodan.md) and [Censys](@/glossary/censys.md) may arrive with variable latency. A configurable grace period (typically 30-60 seconds) accommodates normal network variability without sacrificing timeliness.

## Delivery Guarantees

Stream processing systems provide different levels of delivery guarantees, each with distinct implementation complexity and performance characteristics.

| Guarantee | Description | Implementation Cost | Data Accuracy |
|-----------|-------------|-------------------|---------------|
| **At-most-once** | Events may be lost, never duplicated | Lowest | May miss events |
| **At-least-once** | Events never lost, may be duplicated | Moderate | May count events twice |
| **Exactly-once** | Events processed exactly once | Highest | Perfect accuracy |

True exactly-once semantics require coordination between the stream processor and external systems (databases, message queues). Broadway achieves effectively-exactly-once processing through a combination of:

1. **Acknowledgment tracking**: Each message is acknowledged only after successful processing and persistence
2. **Idempotent writes**: Storage operations use unique event identifiers to detect and skip duplicates
3. **Checkpoint-based recovery**: On failure, processing resumes from the last acknowledged checkpoint

## GenStage and Broadway in Elixir

The Elixir ecosystem's approach to stream processing is built on two complementary libraries that leverage BEAM's process model.

### GenStage

[GenStage](@/glossary/genstage.md) is the foundational library implementing demand-driven data exchange between Elixir processes. It defines three process roles:

```elixir
# Producer: generates events
defmodule OsintProducer do
  use GenStage

  def handle_demand(demand, state) do
    events = fetch_osint_events(state, demand)
    {:noreply, events, update_state(state, events)}
  end
end

# Producer-Consumer: transforms events
defmodule EnrichmentStage do
  use GenStage

  def handle_events(events, _from, state) do
    enriched = Enum.map(events, &enrich_with_context/1)
    {:noreply, enriched, state}
  end
end

# Consumer: processes final events
defmodule StorageConsumer do
  use GenStage

  def handle_events(events, _from, state) do
    Enum.each(events, &persist_finding/1)
    {:noreply, [], state}
  end
end
```

The demand-driven model means consumers request events from upstream producers, creating natural [backpressure](@/glossary/backpressure.md): if a consumer is slow, it requests fewer events, which propagates upstream to slow the producer. No events are buffered beyond what consumers have explicitly requested.

### Broadway

[Broadway](@/glossary/broadway.md) builds on GenStage to provide a higher-level abstraction for production stream processing pipelines:

```elixir
defmodule PrismaticOsint.SecurityFeedPipeline do
  use Broadway

  def start_link(_opts) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {BroadwayKafka.Producer, hosts: [...], topics: ["security-events"]},
        concurrency: 4
      ],
      processors: [
        default: [concurrency: 16, max_demand: 10]
      ],
      batchers: [
        postgresql: [concurrency: 4, batch_size: 100, batch_timeout: 1000],
        meilisearch: [concurrency: 2, batch_size: 50, batch_timeout: 2000]
      ]
    )
  end

  @impl true
  def handle_message(:default, message, _context) do
    enriched = enrich_security_event(message.data)
    message
    |> Message.update_data(fn _ -> enriched end)
    |> Message.put_batcher(select_batcher(enriched))
  end

  @impl true
  def handle_batch(:postgresql, messages, _batch_info, _context) do
    records = Enum.map(messages, & &1.data)
    PrismaticStorage.Ecto.bulk_insert(records)
    messages
  end
end
```

Broadway adds automatic batching, graceful shutdown, telemetry integration, and rate limiting on top of GenStage's demand-driven foundation.

## OSINT Data Streams in Prismatic

The Prismatic Platform processes several categories of real-time data streams using the Broadway/GenStage infrastructure.

| Stream | Source | Volume | Processing | Destination |
|--------|--------|--------|------------|-------------|
| Security events | EASM scanners | ~10K/hour | Enrichment, scoring | PostgreSQL, LiveView |
| OSINT feeds | Shodan, Censys, GreyNoise | Variable | Normalization, dedup | Meilisearch, KuzuDB |
| Certificate transparency | CT log monitors | ~100K/day | Domain matching | Asset inventory |
| DNS changes | Passive DNS feeds | ~50K/day | Anomaly detection | Alert pipeline |
| Quality telemetry | Platform instrumentation | Continuous | Aggregation, trending | ETS, dashboards |

Each stream is implemented as a supervised Broadway pipeline with independent concurrency settings, failure handling, and [backpressure](@/glossary/backpressure.md) configuration. The OTP supervision tree ensures that a failure in one stream pipeline does not affect others.

## LiveView Real-Time Integration

Stream processing results feed directly into Phoenix [LiveView](@/glossary/liveview.md) dashboards through [PubSub](@/glossary/pubsub.md) broadcasts. When a Broadway pipeline processes a security event, it publishes the result to a PubSub topic. LiveView processes subscribed to that topic receive the update and push it to the browser over WebSocket, achieving end-to-end latency from event ingestion to UI update measured in milliseconds.

```elixir
# In Broadway pipeline - after processing
Phoenix.PubSub.broadcast(
  PrismaticWeb.PubSub,
  "security:ratings:#{domain}",
  {:rating_updated, rating}
)

# In LiveView - receiving updates
def handle_info({:rating_updated, rating}, socket) do
  {:noreply, assign(socket, :current_rating, rating)}
end
```

This architecture eliminates polling entirely: the Prismatic Perimeter dashboard at `/perimeter` displays real-time security ratings, asset discovery progress, and compliance status with zero client-side polling overhead.

## Monitoring and Observability

Stream processing pipelines require comprehensive observability to detect processing delays, backpressure buildup, and throughput degradation.

| Metric | Description | Alert Threshold |
|--------|-------------|-----------------|
| Processing latency | Time from event ingestion to output | > 5 seconds |
| Backpressure ratio | Demand vs supply rate | < 0.5 (consumer starving) |
| Failed message rate | Percentage of messages failing processing | > 1% |
| Batch completion time | Time to process a single batch | > 10 seconds |
| Queue depth | Messages waiting in producer buffer | > 10,000 |
| Consumer utilization | Percentage of time consumers are busy | > 90% sustained |

Broadway integrates with Telemetry, emitting events at each pipeline stage that the platform's [observability](@/glossary/observability.md) infrastructure collects, aggregates, and visualizes.

## Related Terms

- [Data Pipeline](@/glossary/data-pipeline.md) - General pipeline pattern including both batch and stream processing
- [Broadway](@/glossary/broadway.md) - Elixir library for concurrent stream processing with batching and backpressure
- [GenStage](@/glossary/genstage.md) - Demand-driven data exchange powering stream pipelines
- [Backpressure](@/glossary/backpressure.md) - Flow control preventing stream processing overload
- [ETL](@/glossary/etl.md) - Extract-Transform-Load pattern, often implemented as streaming pipeline
- [Event Sourcing](@/glossary/event-sourcing.md) - Event-based state management complementing stream processing
- [LiveView](@/glossary/liveview.md) - Real-time UI consuming processed stream data
- [PubSub](@/glossary/pubsub.md) - Internal message distribution bridging pipelines and consumers
- [Shodan](@/glossary/shodan.md) - OSINT data source producing security event streams
- [Censys](@/glossary/censys.md) - Internet asset data source feeding stream pipelines
- [Observability](@/glossary/observability.md) - Monitoring infrastructure for stream pipeline health

## See Also

- [Architecture](@/architecture/_index.md) - Streaming architecture patterns and pipeline topology
- [Technologies](@/technologies/_index.md) - Stream processing stack and library ecosystem
- [Apps](@/apps/_index.md) - Prismatic applications implementing stream processing pipelines

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)