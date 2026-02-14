+++
title = "Prismatic Compression"
weight = 63
[extra]
icon = "archive-box-arrow-down"
color = "zinc"
description = "Data compression and archival for efficient storage and network transfer"
category = "Infrastructure"
files = "65"
status = "Production"
+++

## Overview

Prismatic Compression provides data compression and archival services for the platform. With a continuously growing [OSINT](@/glossary/osint.md) data store, historical intelligence archives, and high-volume inter-node communication, efficient data encoding is essential for both cost control and performance. Compression handles three distinct concerns: reducing storage footprint for historical data, optimizing network transfer between [distributed system](@/glossary/distributed-system.md) components, and managing long-term data retention with configurable archival policies. Across the platform's 90+ applications and millions of accumulated records, Compression saves an estimated 70% of raw storage costs while maintaining sub-millisecond decompression latency for hot data access.

The module implements an adaptive algorithm selection strategy. Rather than applying a single compression algorithm uniformly, it profiles incoming data and selects the optimal algorithm based on data characteristics. Structured JSON payloads from [REST API](@/glossary/rest-api.md) responses compress well with Zstandard's dictionary mode, while binary sensor data from [Prismatic Embodiment](@/apps/prismatic-embodiment.md) achieves better ratios with LZ4. The selection is transparent to callers -- they compress and decompress through a unified interface while the module handles algorithm selection, dictionary management, and format versioning internally. This [adapter pattern](@/glossary/adapter-pattern.md) ensures new compression algorithms can be added without modifying consumer code.

For archival, Compression implements a tiered storage strategy aligned with the platform's [compliance framework](@/glossary/compliance-framework.md) requirements. Recent data remains uncompressed in hot storage for fastest access. Data older than a configurable threshold is compressed and moved to warm storage. Data beyond the retention window is either purged or moved to cold storage with maximum compression, depending on regulatory requirements tracked by [Prismatic CER](@/apps/prismatic-cer.md) under [NIS2](@/glossary/nis2.md) and [GDPR](@/glossary/gdpr.md) retention mandates.

## Architecture

```
Input Data → Profiler → Algorithm Selector → Codec Engine → Output
     ↓           ↓              ↓                  ↓            ↓
  Type Tag    Data Stats    Zstd/LZ4/Gzip      Parallel      Compressed
  Size Est    Entropy       Dictionary Mgmt     Streaming     + Metadata
  Priority    Pattern       Level Selection     Chunking      + Checksum
  Metadata    Classify      Fallback Chain      Pipeline      + Version
```

The module is organized around a **Codec [Registry](@/glossary/registry-otp.md)**, an **Archival Scheduler**, and a **Transfer Optimizer**. The Codec Registry maintains available compression algorithms with their performance profiles and selects the optimal codec per data type. The Archival Scheduler is a periodic [GenServer](@/glossary/genserver.md) that scans storage tables, identifies data eligible for archival or purging, and processes it according to configured retention policies. The Transfer Optimizer wraps inter-node [Erlang](@/glossary/beam.md) distribution with optional compression for large [message passing](@/glossary/message-passing.md) payloads, configurable per message type.

All operations are instrumented with [Telemetry](@/glossary/telemetry.md) events reporting compression ratios, processing times, and storage savings for [observability](@/glossary/observability.md).

## Key Features

### Compression Algorithms
- Zstandard (zstd) for general-purpose compression with trained dictionary support
- LZ4 for high-speed, moderate compression suitable for real-time [data pipeline](@/glossary/data-pipeline.md)s
- Gzip for compatibility with external systems and HTTP content encoding
- Adaptive algorithm selection profiling data characteristics for optimal codec choice

### Archival Management
- Time-based data archival with progressive compression (warm tier, cold tier)
- Cold storage tier management with transparent decompression on read
- Retrieval API with automatic format detection and decompression
- Retention policy enforcement integrated with [compliance framework](@/glossary/compliance-framework.md) requirements from CER

### Transfer Optimization
- HTTP response compression with content-type-aware algorithm selection
- [WebSocket](@/glossary/websocket.md) frame compression for [LiveView](@/glossary/liveview.md) data push efficiency
- Inter-node Erlang distribution compression for large message payloads in [cluster](@/glossary/cluster.md) deployments
- [Stream processing](@/glossary/stream-processing.md) compression for large dataset exports without memory buffering

### Monitoring and Statistics
- Real-time compression ratio tracking per algorithm and data type via [metrics](@/glossary/metrics.md) collection
- Storage tier utilization dashboards with capacity planning projections
- [Circuit breaker](@/glossary/circuit-breaker.md) on compression failures to prevent pipeline stalls
- Dictionary effectiveness monitoring with automatic retraining triggers

## Usage

```elixir
# Compress data with automatic algorithm selection
{:ok, compressed} = PrismaticCompression.compress(data, profile: :api_response)
# => %Compressed{algorithm: :zstd, ratio: 0.23, original_size: 45_200, compressed_size: 10_396}

# Compress with explicit algorithm and level
{:ok, compressed} = PrismaticCompression.compress(data, algorithm: :zstd, level: 9)

# Archive old OSINT signals to warm storage
{:ok, stats} = PrismaticCompression.archive(:signals, older_than: ~D[2025-01-01])
# => %{archived: 1_245_000, compressed_size_mb: 340, original_size_mb: 2_100, ratio: 0.16}

# Read archived data with transparent decompression
{:ok, data} = PrismaticCompression.read_archived(archive_id)

# Get compression statistics for capacity planning
{:ok, stats} = PrismaticCompression.storage_stats()
# => %{hot_gb: 45, warm_gb: 120, cold_gb: 890, total_savings_pct: 72}
```

## Integration Points

- **[Prismatic Storage](@/apps/prismatic-storage.md)** -- Storage adapters use Compression for transparent data encoding at the persistence layer
- **[Prismatic CER](@/apps/prismatic-cer.md)** -- Defines retention policies that Compression enforces during archival operations
- **[Prismatic API](@/apps/prismatic-api.md)** -- HTTP response compression for [REST API](@/glossary/rest-api.md) gateway endpoints
- **[Prismatic Embodiment](@/apps/prismatic-embodiment.md)** -- High-volume sensor [stream processing](@/glossary/stream-processing.md) benefits from streaming compression

## Related Components

- [Prismatic Storage](@/apps/prismatic-storage.md) -- Storage adapters use Compression for transparent data encoding
- [Prismatic CER](@/apps/prismatic-cer.md) -- Retention policies governing archival and purge schedules
- [Prismatic Embodiment](@/apps/prismatic-embodiment.md) -- High-volume sensor data benefits from streaming compression
- [Prismatic API](@/apps/prismatic-api.md) -- HTTP response compression for REST endpoints

## Related Agents

- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures compression implementations follow OTP patterns and [fault tolerance](@/glossary/fault-tolerance.md) principles
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews tiered storage architecture decisions for scalability

## Related Capabilities

- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Compression metrics feed into platform-wide observability dashboards
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Storage tier utilization and compression ratio monitoring
- [Quality Gates](@/capabilities/quality-gates.md) -- Compression correctness verified through round-trip property tests
