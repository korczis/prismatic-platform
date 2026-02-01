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

Prismatic Signals processes real-time event streams for threat detection, anomaly identification, and pattern recognition. It provides a streaming pipeline that ingests signals from OSINT sources, network monitoring, and security tools, applying rule-based and statistical detection to identify threats in real time.

## Key Features

### Stream Processing
- GenStage-based backpressure-aware pipeline
- Configurable processing stages with fan-out/fan-in
- Windowed aggregation (tumbling, sliding, session)
- Late event handling and watermarking

### Detection Engine
- Rule-based detection with YAML-defined rules
- Statistical anomaly detection (z-score, CUSUM)
- Pattern matching across event sequences
- Correlation of signals from multiple sources

### Signal Management
- Signal deduplication and normalization
- Priority routing based on severity
- Signal enrichment from context sources
- Retention policies with configurable TTLs

## Architecture

```
Sources → Ingestion → Normalization → Detection → Correlation → Alert
              ↓             ↓              ↓            ↓
         Rate Limit    Dedup/Enrich   Rule Engine   Multi-Source
         Backpressure  Schema Map     Anomaly Det   Pattern Match
```

## Usage

```elixir
# Subscribe to threat signals
PrismaticSignals.subscribe(:high_severity, fn signal ->
  Logger.warning("Threat detected: #{signal.description}")
end)

# Emit a signal
PrismaticSignals.emit(%Signal{
  source: :shodan,
  type: :exposed_service,
  severity: :medium,
  entity: "example.com",
  data: %{port: 9200, service: "elasticsearch"}
})

# Query signal history
{:ok, signals} = PrismaticSignals.query(
  entity: "example.com",
  from: ~U[2026-01-01 00:00:00Z],
  severity: [:high, :critical]
)
```
