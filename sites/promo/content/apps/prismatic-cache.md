+++
title = "Prismatic Cache"
weight = 15
[extra]
icon = "zap"
color = "yellow"
description = "Multi-layer caching system with ETS, Redis, and intelligent invalidation"
category = "Infrastructure"
files = "195"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Cache provides a multi-layer caching system that dramatically reduces latency and external API calls across the platform. It implements an L1/L2/L3 cache hierarchy: L1 (process-local ETS) for sub-microsecond access, L2 (shared ETS) for cross-process caching, and L3 (Redis) for distributed caching across nodes.

For an intelligence platform that queries dozens of [OSINT sources](/osint/) with strict rate limits, effective caching is not a performance optimization -- it is a functional necessity. Prismatic Cache ensures that repeated queries to [Shodan](/osint/shodan/), [Censys](/osint/censys/), [VirusTotal](/osint/virustotal/), and other sources hit local cache instead of burning API quota.

## Key Features

### Multi-Layer Cache Hierarchy

```elixir
# Transparent multi-layer cache with automatic fallthrough
{:ok, result} = PrismaticCache.fetch("shodan:host:1.2.3.4", fn ->
  # Only called if not in any cache layer
  Shodan.host("1.2.3.4")
end, ttl: :timer.hours(24))

# Cache flow:
# 1. Check L1 (process ETS) → hit? return immediately (~1us)
# 2. Check L2 (shared ETS)  → hit? promote to L1, return (~10us)
# 3. Check L3 (Redis)       → hit? promote to L1+L2, return (~1ms)
# 4. Execute function        → store in all layers, return
```

### Cache Configuration

```elixir
# Per-source cache TTL configuration
config :prismatic_cache, ttl_config: %{
  # OSINT sources
  "shodan:*" => :timer.hours(24),
  "censys:*" => :timer.hours(12),
  "virustotal:*" => :timer.hours(6),
  "abuseipdb:*" => :timer.hours(1),
  "greynoise:*" => :timer.hours(4),

  # Czech registries (rarely change)
  "ares:*" => :timer.hours(168),      # 7 days
  "justice:*" => :timer.hours(168),
  "rzp:*" => :timer.hours(168),

  # Sanctions lists (updated frequently)
  "eu_sanctions:*" => :timer.hours(24),
  "ofac:*" => :timer.hours(24),

  # Default
  "*" => :timer.hours(1)
}
```

### Intelligent Invalidation

```elixir
# Invalidate specific cache entry
PrismaticCache.invalidate("shodan:host:1.2.3.4")

# Pattern-based invalidation
PrismaticCache.invalidate_pattern("ares:*")

# Time-based invalidation (for stale data)
PrismaticCache.invalidate_older_than("eu_sanctions:*", :timer.hours(24))

# Event-driven invalidation (when source data changes)
PrismaticCache.subscribe(:invalidation_events)
PrismaticCache.publish_invalidation("shodan:host:1.2.3.4", reason: :data_updated)
```

### Cache Statistics

```elixir
# Get cache performance metrics
{:ok, stats} = PrismaticCache.stats()
# => %{
#   l1: %{hits: 45_230, misses: 1_200, hit_rate: 0.974, size: 12_450},
#   l2: %{hits: 8_900, misses: 3_100, hit_rate: 0.741, size: 45_230},
#   l3: %{hits: 2_800, misses: 300, hit_rate: 0.903, size: 120_000},
#   overall_hit_rate: 0.992,
#   api_calls_saved: 56_930,
#   estimated_cost_saved: "$284.65"  # Based on API pricing
# }

# Per-source statistics
{:ok, source_stats} = PrismaticCache.stats_by_source()
# => %{
#   "shodan" => %{hits: 12_000, misses: 200, savings: "$120.00"},
#   "virustotal" => %{hits: 8_500, misses: 150, savings: "$85.00"},
#   ...
# }
```

## Architecture

```
Application Request
      ↓
  PrismaticCache.fetch/3
      ↓
┌─────────────┐    miss    ┌─────────────┐    miss    ┌─────────────┐
│ L1: Process │ ────────→  │ L2: Shared  │ ────────→  │ L3: Redis   │
│    ETS      │            │    ETS      │            │ (Distributed)│
│   (~1 us)   │            │  (~10 us)   │            │   (~1 ms)   │
└─────────────┘            └─────────────┘            └─────────────┘
                                                            │ miss
                                                            ↓
                                                     Origin Function
                                                     (API call, DB query)
                                                            │
                                                            ↓
                                                    Store in L1+L2+L3
```

### Response Cache (API Layer)

The [Prismatic API](/apps/prismatic-api/) leverages a specialized response cache for HTTP responses:

```elixir
defmodule PrismaticCache.ResponseCache do
  @doc "Cache API responses with content-based ETags"
  def cache_response(key, response, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, :timer.minutes(5))
    etag = generate_etag(response)

    PrismaticCache.put(key, %{
      body: response,
      etag: etag,
      cached_at: DateTime.utc_now()
    }, ttl: ttl)
  end
end
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Storage](/apps/prismatic-storage/) | Cacheable trait implementation |
| [Prismatic API](/apps/prismatic-api/) | API response caching |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | OSINT query result caching |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Cache hit/miss metrics |

## Cache Warming

```elixir
# Pre-warm cache for frequently accessed entities
PrismaticCache.warm("ares", fn ->
  # Load top-accessed Czech companies
  Ares.get_top_companies(limit: 1000)
end)

# Scheduled cache warming (via GenServer)
PrismaticCache.schedule_warm("eu_sanctions", interval: :timer.hours(24))
```

## Related Agents

- **performance-optimizer** - Cache configuration tuning based on access patterns
- **osint-intelligence-operative** - Cache-aware OSINT query execution

## Production Status

**Status**: Production Core
**Cache Layers**: 3 (ETS process, ETS shared, Redis)
**Overall Hit Rate**: 99.2%
**API Calls Saved**: 56K+ daily
**Memory Usage**: L1: 50MB, L2: 200MB, L3: 2GB
