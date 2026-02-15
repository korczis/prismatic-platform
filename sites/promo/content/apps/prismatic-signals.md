+++
title = "Prismatic Signals"
weight = 29
[extra]
icon = "signal"
color = "rose"
description = "Real-time signal processing and event stream analysis for threat detection"
category = "Intelligence"
files = "195"
status = "Production"
+++

## Overview

Prismatic Signals processes real-time event streams for threat detection, anomaly identification, and pattern recognition across the entire platform. It provides a streaming pipeline that ingests signals from [OSINT](@/glossary/osint.md) sources, network monitoring, security tools, and internal platform events, applying rule-based and statistical detection to identify threats as they emerge. The signal processing pipeline is built on [GenStage](@/glossary/genstage.md), [Elixir](@/glossary/elixir.md)'s demand-driven data processing framework, providing automatic [backpressure](@/glossary/backpressure.md) management that naturally slows ingestion when downstream consumers cannot keep pace.

Signals flow through a multi-stage pipeline: ingestion with [rate limiting](@/glossary/rate-limiting.md), normalization to a common schema, enrichment from context sources, detection through rule and anomaly engines, cross-source correlation, and alert generation for signals that exceed severity thresholds. Each stage runs as an independent supervised process, enabling horizontal scaling of bottleneck stages without redesigning the pipeline. The architecture leverages [OTP](@/glossary/otp.md) supervision for [fault tolerance](@/glossary/fault-tolerance.md) -- if any processing stage crashes, it restarts independently without affecting other stages.

The platform depends on `phoenix_pubsub` for internal event distribution, `circular_buffer` for fixed-size signal history windows, and the `statistics` library for anomaly detection computations. Signal state is checkpointed to [ETS](@/glossary/ets.md) for fast recovery, ensuring at-least-once processing guarantees. Integration with [Prismatic Bifurcation](@/apps/prismatic-bifurcation.md) and [Prismatic Blackboard](@/apps/prismatic-blackboard.md) enables cross-domain signal correlation through shared epistemic state.

## Architecture

```
Sources --> Ingestion --> Normalization --> Enrichment --> Detection --> Correlation --> Alert
                |             |              |            |            |
           Rate Limit    Dedup/Schema    Context      Rule Engine  Multi-Source
           Backpressure  Mapping         Lookup       Anomaly Det  Temporal
           Ordering      Type Coerce     Trait Data   Pattern      Windowing
```

The pipeline leverages GenStage producer-consumer topology with configurable fan-out/fan-in at each stage. The ingestion stage acts as the producer, metering incoming signals through rate limiters and ordering buffers. Normalization and enrichment stages operate as producer-consumers, transforming and augmenting signals before passing them downstream. The detection stage runs rule engines and anomaly detectors in parallel, and the correlation stage performs multi-source temporal windowing to identify complex threat patterns spanning multiple signal sources.

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticSignals` | Main API for signal emission, subscription, and querying |
| `PrismaticSignals.Application` | OTP Application with supervised pipeline stages |
| `PrismaticSignals.Pipeline.Ingestion` | GenStage producer with rate limiting and backpressure |
| `PrismaticSignals.Pipeline.Normalization` | Schema normalization, deduplication, and type coercion |
| `PrismaticSignals.Pipeline.Enrichment` | Context lookup from trait data, geolocation, and threat intel |
| `PrismaticSignals.Pipeline.Detection` | Rule-based and statistical anomaly detection engine |
| `PrismaticSignals.Pipeline.Correlation` | Multi-source temporal windowing and pattern correlation |
| `PrismaticSignals.Pipeline.Alert` | Alert generation, routing, and severity classification |
| `PrismaticSignals.Rules` | YAML-defined detection rules with Sigma compatibility |
| `PrismaticSignals.Anomaly` | Statistical anomaly detection (z-score, CUSUM, Holt-Winters) |
| `PrismaticSignals.Window` | Tumbling, sliding, and session window implementations |

## Configuration

```elixir
config :prismatic_signals,
  # Pipeline configuration
  ingestion_rate_limit: 10_000,  # signals per second
  normalization_concurrency: 4,
  detection_concurrency: 8,
  correlation_window: :timer.minutes(5),

  # Detection thresholds
  anomaly_z_score_threshold: 3.0,
  rule_match_severity_minimum: :medium,

  # Retention
  signal_ttl: :timer.hours(24),
  archive_after: :timer.days(7),

  # PubSub
  pubsub_name: PrismaticSignals.PubSub
```

## API Reference

```elixir
# Subscribe to high-severity threat signals
PrismaticSignals.subscribe(:high_severity, fn signal ->
  Logger.warning("Threat detected: #{signal.description}")
end)

# Emit a signal into the processing pipeline
PrismaticSignals.emit(%Signal{
  source: :shodan,
  type: :exposed_service,
  severity: :medium,
  entity: "example.com",
  data: %{port: 9200, service: "elasticsearch"}
})

# Query signal history with filtering
{:ok, signals} = PrismaticSignals.query(
  entity: "example.com",
  from: ~U[2026-01-01 00:00:00Z],
  severity: [:high, :critical],
  limit: 100
)

# Aggregate signal statistics over time windows
{:ok, stats} = PrismaticSignals.stats("example.com", window: :last_24h)
# => %{total: 1247, by_severity: %{low: 980, medium: 210, high: 52, critical: 5}}

# Define a detection rule
PrismaticSignals.Rules.define(%{
  name: "exposed_elasticsearch",
  condition: %{type: :exposed_service, data: %{port: 9200}},
  severity: :high,
  action: :alert
})
```

## Testing

```bash
mix test apps/prismatic_signals/test
mix test apps/prismatic_signals/test --cover
mix test apps/prismatic_signals/test --only property
```

| Test Category | Tests | What It Verifies |
|--------------|-------|------------------|
| Pipeline Flow | 15 | End-to-end signal processing through all stages |
| Backpressure | 8 | GenStage demand management under load |
| Detection Rules | 20 | Rule matching accuracy, Sigma compatibility |
| Anomaly Detection | 12 | Z-score, CUSUM statistical accuracy |
| Windowing | 10 | Tumbling, sliding, session window correctness |
| Correlation | 8 | Multi-source temporal pattern identification |

## Integration Points

- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Detection rules applied during signal processing
- **[Prismatic OSINT Monitoring](@/apps/prismatic-osint-monitoring.md)** -- OSINT change events ingested as signals
- **[Prismatic Traits](@/apps/prismatic-traits.md)** -- Trait data used for signal enrichment and context
- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Security-relevant signals feed rating adjustments
- **[Prismatic Bifurcation](@/apps/prismatic-bifurcation.md)** -- Epistemic branching when contradictory signals arrive
- **[Prismatic Blackboard](@/apps/prismatic-blackboard.md)** -- Shared state for cross-domain signal correlation
- **[Prismatic Telemetry](@/apps/prismatic-telemetry.md)** -- Pipeline throughput and latency metrics

## NABLA Compliance

Signal processing operates under strict NABLA epistemic constraints. The Signal Plurality axiom is enforced at the correlation stage -- no threat conclusion is established from a single signal source. Cross-source correlation requires at least two independent signals before elevating severity. Contradiction Preservation is maintained when conflicting signals arrive (e.g., one source reports a port open while another reports it closed); both signals are preserved with timestamps and the contradiction is surfaced to analysts rather than being silently resolved. Provenance is Mandatory for every signal: source identifier, collection timestamp, and processing chain are attached as immutable metadata. Time Decay is implemented through configurable TTLs ensuring that stale signals lose influence in correlation computations.

## Performance

| Metric | Value |
|--------|-------|
| Ingestion throughput | 10,000+ signals/second |
| Detection latency (P99) | < 50ms per signal |
| Correlation window | 5-minute sliding window |
| Alert generation latency | < 100ms from detection |
| Signal retention | 24 hours hot, 7 days archive |
| Backpressure activation | Automatic under load |

## Related Resources

- [Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md) -- Analytical queries over historical signal data
- [Prismatic Hawkeye](@/apps/prismatic-hawkeye.md) -- Visitor behavior signals from web traffic analysis
- [Prismatic Suppression](@/apps/prismatic-suppression.md) -- Alert noise reduction for high-volume signal streams
