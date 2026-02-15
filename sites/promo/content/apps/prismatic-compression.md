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

Prismatic Compression provides data compression and archival services for the platform. With a continuously growing [OSINT](@/glossary/osint.md) data store, historical intelligence archives, and high-volume inter-node communication, efficient data encoding is essential for both cost control and performance. Compression handles three distinct concerns: reducing storage footprint for historical data, optimizing network transfer between [distributed system](@/glossary/distributed-system.md) components, and managing long-term data retention with configurable archival policies.

The module implements an adaptive algorithm selection strategy. Rather than applying a single compression algorithm uniformly, it profiles incoming data and selects the optimal algorithm based on data characteristics. Structured JSON payloads from [REST API](@/glossary/rest-api.md) responses compress well with Zstandard's dictionary mode, while binary sensor data from [Prismatic Embodiment](/apps/prismatic-embodiment/) achieves better ratios with LZ4. The selection is transparent to callers -- they compress and decompress through a unified interface while the module handles algorithm selection, dictionary management, and format versioning internally. This [adapter pattern](@/glossary/adapter-pattern.md) ensures new compression algorithms can be added without modifying consumer code.

For archival, Compression implements a tiered storage strategy aligned with the platform's [compliance framework](@/glossary/compliance-framework.md) requirements. Recent data remains uncompressed in hot storage for fastest access. Data older than a configurable threshold is compressed and moved to warm storage. Data beyond the retention window is either purged or moved to cold storage with maximum compression, depending on regulatory requirements tracked by [Prismatic CER](/apps/prismatic-cer/) under [NIS2](@/glossary/nis2.md) and [GDPR](@/glossary/gdpr.md) retention mandates. Across the platform's 90+ applications and millions of accumulated records, Compression saves an estimated 70% of raw storage costs while maintaining sub-millisecond decompression latency for hot data access.

## Architecture

The module is organized around a Codec [Registry](@/glossary/registry-otp.md), an Archival Scheduler, and a Transfer Optimizer.

```
Input Data --> Profiler --> Algorithm Selector --> Codec Engine --> Output
     |           |              |                  |            |
  Type Tag    Data Stats    Zstd/LZ4/Gzip      Parallel      Compressed
  Size Est    Entropy       Dictionary Mgmt     Streaming     + Metadata
  Priority    Pattern       Level Selection     Chunking      + Checksum
  Metadata    Classify      Fallback Chain      Pipeline      + Version
```

The Codec Registry maintains available compression algorithms with their performance profiles and selects the optimal codec per data type. The Archival Scheduler is a periodic [GenServer](@/glossary/genserver.md) that scans storage tables, identifies data eligible for archival or purging, and processes it according to configured retention policies. The Transfer Optimizer wraps inter-node [Erlang](@/glossary/beam.md) distribution with optional compression for large [message passing](@/glossary/message-passing.md) payloads, configurable per message type.

All operations are instrumented with [Telemetry](@/glossary/telemetry.md) events reporting compression ratios, processing times, and storage savings for [observability](@/glossary/observability.md).

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCompression` | Public facade: `compress/2`, `decompress/1`, `archive/2`, `read_archived/1` |
| `PrismaticCompression.Engine` | Core compression/decompression engine with algorithm dispatch |
| `PrismaticCompression.Application` | OTP application entry point and supervisor |
| `PrismaticCompression.CodecRegistry` | Algorithm registry with performance profiles and selection logic |
| `PrismaticCompression.ArchivalScheduler` | Periodic GenServer for tiered archival processing |
| `PrismaticCompression.TransferOptimizer` | Inter-node message compression for distributed deployments |

The Engine module handles the actual compression and decompression operations, dispatching to the appropriate algorithm implementation based on the codec selected by the registry. The Application module starts the supervision tree including the ArchivalScheduler for periodic background processing.

## Configuration

```elixir
config :prismatic_compression,
  default_algorithm: :zstd,
  zstd_level: 3,
  lz4_acceleration: 1,
  adaptive_selection: true,
  archival_interval: :timer.hours(6),
  hot_threshold_days: 30,
  warm_threshold_days: 180,
  cold_threshold_days: 365,
  dictionary_path: "priv/compression/dictionaries/",
  circuit_breaker_threshold: 5
```

Configuration controls the default compression algorithm, algorithm-specific tuning parameters, adaptive selection toggle, archival scheduling interval, and tiered storage thresholds. Dictionary path specifies where trained Zstandard dictionaries are stored for domain-specific compression optimization. The circuit breaker threshold prevents compression pipeline stalls when the engine encounters persistent failures.

## API Reference

```elixir
# Compress data with automatic algorithm selection
{:ok, compressed} = PrismaticCompression.compress(data, profile: :api_response)
# => %Compressed{algorithm: :zstd, ratio: 0.23, original_size: 45_200, compressed_size: 10_396}

# Compress with explicit algorithm and level
{:ok, compressed} = PrismaticCompression.compress(data, algorithm: :zstd, level: 9)

# Decompress data with automatic format detection
{:ok, original} = PrismaticCompression.decompress(compressed)

# Archive old OSINT signals to warm storage
{:ok, stats} = PrismaticCompression.archive(:signals, older_than: ~D[2025-01-01])
# => %{archived: 1_245_000, compressed_size_mb: 340, original_size_mb: 2_100, ratio: 0.16}

# Read archived data with transparent decompression
{:ok, data} = PrismaticCompression.read_archived(archive_id)

# Get compression statistics for capacity planning
{:ok, stats} = PrismaticCompression.storage_stats()
# => %{hot_gb: 45, warm_gb: 120, cold_gb: 890, total_savings_pct: 72}
```

## Testing

Unit tests verify round-trip compression/decompression correctness for all supported algorithms across a range of data types and sizes. Archival tests verify correct tier classification, data movement, and transparent decompression on read. Property-based tests using StreamData generate random binary data to verify that compress-then-decompress always returns the original data.

Integration tests exercise the full archival pipeline with realistic data volumes, verifying that retention policies are correctly enforced and that storage tier transitions maintain data integrity. Performance benchmarks using Benchee validate that compression and decompression meet latency targets.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic Storage](/apps/prismatic-storage/) | Storage adapters use Compression for transparent data encoding |
| [Prismatic CER](/apps/prismatic-cer/) | Defines retention policies enforced during archival operations |
| [Prismatic API](/apps/prismatic-api/) | HTTP response compression for REST API gateway endpoints |
| [Prismatic Embodiment](/apps/prismatic-embodiment/) | High-volume sensor stream processing benefits from streaming compression |

## NABLA Compliance

| NABLA Axiom | Compression Enforcement | Implementation |
|-------------|------------------------|----------------|
| Provenance Mandatory | Compressed data retains metadata including algorithm version and checksum | Compression envelope includes algorithm, level, and integrity hash |
| Time Decay | Archival tiers implement time-based data lifecycle management | Hot/warm/cold tier thresholds enforce temporal data handling |

Compression is a low-level infrastructure module and does not produce intelligence products directly. NABLA compliance is primarily relevant for data integrity and provenance metadata preservation through compression/decompression cycles.

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Zstd compress (1MB) | < 5ms | Level 3 default |
| Zstd decompress (1MB) | < 1ms | Fast decompression path |
| LZ4 compress (1MB) | < 2ms | High-speed mode |
| LZ4 decompress (1MB) | < 0.5ms | Near-memory-bandwidth speed |
| Algorithm selection | < 0.1ms | Profile lookup |
| Archive retrieval | < 10ms | Including decompression |

Storage savings across the platform average 70% with adaptive algorithm selection.

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 64 MB | 256 MB (with dictionaries) |
| CPU | 1 core | 2 cores |

Telemetry events: `[:prismatic, :compression, :compress]`, `[:prismatic, :compression, :decompress]`, `[:prismatic, :compression, :archive]`. Metrics include compression ratio, processing time, and storage tier utilization.

## Related Resources

- [Prismatic Storage](/apps/prismatic-storage/) -- Storage adapters using Compression for transparent encoding
- [Prismatic CER](/apps/prismatic-cer/) -- Retention policies governing archival and purge schedules
- [Prismatic Embodiment](/apps/prismatic-embodiment/) -- High-volume sensor data benefits from streaming compression
- [Prismatic API](/apps/prismatic-api/) -- HTTP response compression for REST endpoints
- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures compression implementations follow OTP patterns
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews tiered storage architecture decisions
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Compression metrics feed into platform-wide observability
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Storage tier utilization and compression ratio monitoring
- [Quality Gates](@/capabilities/quality-gates.md) -- Compression correctness verified through round-trip property tests
