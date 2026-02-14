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

Prismatic Signals processes real-time event streams for threat detection, anomaly identification, and pattern recognition across the entire platform. It provides a streaming pipeline that ingests signals from [OSINT](@/glossary/osint.md) sources, network monitoring, security tools, and internal platform events, applying rule-based and statistical detection to identify threats as they emerge.

The signal processing pipeline is built on [GenStage](@/glossary/genstage.md), [Elixir](@/glossary/elixir.md)'s demand-driven data processing framework. This architecture provides automatic [backpressure](@/glossary/backpressure.md) management -- when downstream consumers cannot keep up with signal volume, the pipeline naturally slows ingestion rather than dropping events or exhausting memory. This is critical for security workloads where losing a signal could mean missing a threat indicator.

Signals flow through a multi-stage pipeline: ingestion with [rate limiting](@/glossary/rate-limiting.md), normalization to a common schema, enrichment from context sources, detection through rule and anomaly engines, cross-source correlation, and finally alert generation for signals that exceed severity thresholds. Each stage runs as an independent supervised process, enabling horizontal scaling of bottleneck stages without redesigning the pipeline.

## Architecture

```
Sources → Ingestion → Normalization → Enrichment → Detection → Correlation → Alert
              ↓             ↓              ↓            ↓            ↓
         Rate Limit    Dedup/Schema    Context      Rule Engine  Multi-Source
         Backpressure  Mapping         Lookup       Anomaly Det  Temporal
         Ordering      Type Coerce     Trait Data   Pattern      Windowing
```

The pipeline leverages [OTP](@/glossary/otp.md) supervision for [fault tolerance](@/glossary/fault-tolerance.md). If any processing stage crashes, it restarts independently without affecting other stages. Signal state is checkpointed to [ETS](@/glossary/ets.md) for fast recovery, ensuring at-least-once processing guarantees.

## Key Features

### Stream Processing
- GenStage-based backpressure-aware pipeline with demand-driven flow control
- Configurable processing stages with fan-out/fan-in topology support
- Windowed aggregation (tumbling, sliding, and session windows)
- Late event handling with watermarking and out-of-order correction

### Detection Capabilities
- Rule-based detection with YAML-defined rules and Sigma compatibility
- Statistical anomaly detection using z-score, CUSUM, and Holt-Winters methods
- [Pattern matching](@/glossary/pattern-matching.md) across event sequences with temporal constraints
- Multi-source signal correlation for complex threat identification

### Signal Management
- Signal deduplication with configurable time windows and key functions
- Priority routing based on severity classification and entity criticality
- Signal enrichment from trait data, geolocation, and [threat intelligence](@/glossary/threat-intelligence.md)
- Retention policies with configurable TTLs and archival to cold storage

## Usage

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

# Aggregate signal statistics
{:ok, stats} = PrismaticSignals.stats("example.com", window: :last_24h)
# => %{total: 1247, by_severity: %{low: 980, medium: 210, high: 52, critical: 5}}
```

## Integration Points

- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Detection rules applied during signal processing
- **[Prismatic OSINT Monitoring](@/apps/prismatic-osint-monitoring.md)** -- OSINT change events ingested as signals
- **[Prismatic Traits](@/apps/prismatic-traits.md)** -- Trait data used for signal enrichment and context
- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Security-relevant signals feed rating adjustments

## Related Components

- [Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md) -- Analytical queries over historical signal data
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Pipeline performance [metrics](@/glossary/metrics.md) and throughput monitoring
- [Prismatic Hawkeye](@/apps/prismatic-hawkeye.md) -- Visitor behavior signals from web traffic analysis

## Related Agents

- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alert generation from high-severity signal detections
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures signal-based conclusions carry full provenance chains
- [GitLab Security Specialist](@/agents/gitlab-security-specialist-agent.md) -- Security signal analysis for threat detection pipeline validation

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous signal stream processing with sub-second detection latency
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source signal correlation for complex threat identification
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Signal plurality enforcement requiring multiple independent sources for beliefs
