+++
title = "Prismatic OSINT Sources"
weight = 67
[extra]
icon = "squares-2x2"
color = "teal"
description = "OSINT source registry and adapter management for 121+ intelligence sources"
category = "OSINT"
files = "260"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Sources manages the registry and lifecycle of all 121+ OSINT source adapters within the Prismatic Platform. It provides source discovery, health monitoring, capability querying, and unified access to all intelligence sources through a consistent [adapter pattern](@/glossary/adapter-pattern.md) [protocol](@/glossary/protocol.md). Every adapter implements the same [behaviour](@/glossary/behaviour.md) contract, ensuring that consumers can query any source -- from network intelligence to [threat intelligence](@/glossary/threat-intelligence.md) feeds -- through a single, uniform API without knowledge of source-specific authentication, pagination, or data format details.

The source registry maintains a capability-based catalog backed by [ETS](@/glossary/ets.md), enabling O(1) lookups when the platform needs to find all sources that support a particular query type such as IP reputation, domain intelligence, or [sanctions screening](@/glossary/sanctions-screening.md). Each source entry tracks availability status, response latency percentiles, [rate limiting](@/glossary/rate-limiting.md) quotas, and credential validity, providing the orchestration layer with real-time intelligence about which sources are healthy, cost-effective, and responsive for a given query.

Multi-source parallel querying enables the platform to fan out intelligence requests across multiple adapters simultaneously, collecting results through [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) coordination and deduplicating findings with [entity resolution](@/glossary/entity-resolution.md) algorithms. Source priority ordering and cost-aware selection ensure that expensive commercial APIs are queried only when free or lower-cost sources cannot satisfy the information requirement, optimizing operational costs while maintaining intelligence completeness.

## Architecture

```
Query Request ──> Source Selector ──> Parallel Dispatcher ──> Result Aggregator
      │                 │                     │                       │
  Capability         Priority          Per-Source Worker         Deduplication
  Requirements       Cost Model        Rate Limiter             Normalization
  Confidence         Availability      Circuit Breaker          Confidence Score
      │                 │                     │                       │
      └─────────────────┴─────────────────────┴───────────────────────┘
                                  │
                           Source Registry (ETS) ──> Health Monitor
                                  │
                           Credential Manager ──> Auth Rotation
```

All source selection and result aggregation logic follows [pure function](@/glossary/pure-function.md) principles. Network requests execute in isolated worker processes with [circuit breaker](@/glossary/circuit-breaker.md) patterns and [backpressure](@/glossary/backpressure.md) mechanisms preventing cascade failures when individual sources become unavailable.

## Key Features

### Source Registry
- Centralized catalog of all 121+ OSINT sources with capability metadata and health status
- Capability-based source discovery enabling queries like "find all sources supporting IP reputation lookup"
- Health monitoring and availability tracking with automatic source degradation and recovery detection
- Rate limit management per source with token bucket algorithms and quota tracking

### Adapter Protocol
- Unified [protocol](@/glossary/protocol.md) interface for all OSINT queries with structured request/response contracts
- Structured result normalization converting source-specific formats to platform-standard schemas
- Error handling with source-specific context including retry recommendations and degradation status
- Credential and authentication management supporting API keys, [OAuth2](@/glossary/oauth2.md), and certificate-based auth

### Source Orchestration
- Multi-source parallel querying with configurable concurrency limits and timeout policies
- Result deduplication across sources using [entity resolution](@/glossary/entity-resolution.md) and [confidence scoring](@/glossary/confidence-scoring.md)
- Source priority and fallback ordering with cost-aware selection minimizing API expenditure
- [Telemetry](@/glossary/telemetry.md) emission for query latency, source utilization, and cache hit [metrics](@/glossary/metrics.md)

## Source Categories

| Category | Sources | Examples |
|----------|---------|---------|
| Network Intelligence | 15+ | Shodan, Censys, BinaryEdge |
| Domain/DNS | 10+ | SecurityTrails, WHOIS, crt.sh |
| Threat Intelligence | 12+ | VirusTotal, OTX, ThreatFox |
| Business/Financial | 8+ | ARES, Open Corporates, OFAC |
| Czech Registries | 15+ | Justice.cz, CEDR, RZP |
| Breach/Leak | 5+ | HIBP, DeHashed, IntelX |
| Vulnerability | 6+ | NVD, Exploit-DB, OSV |

## Usage

```elixir
# List all available sources with health status
{:ok, sources} = PrismaticOsintSources.list(include_health: true)
# => [%{name: "shodan", status: :healthy, latency_p99: 230}, ...]

# Query by capability
{:ok, sources} = PrismaticOsintSources.with_capability(:ip_lookup)
# => [%{name: "shodan"}, %{name: "censys"}, %{name: "binary_edge"}]

# Unified multi-source query with parallel execution
{:ok, results} = PrismaticOsintSources.query("example.com",
  sources: [:shodan, :censys, :crtsh],
  parallel: true,
  deduplicate: true
)
# => %{findings: [...], sources_queried: 3, confidence: 0.89}

# Check source health across all adapters
{:ok, health} = PrismaticOsintSources.health_report()
```

## Integration Points

- **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** -- Core OSINT infrastructure consuming source registry data for query routing
- **[Prismatic OSINT Business](@/apps/prismatic-osint-business-financial.md)** -- Business intelligence adapters registered as sources
- **[Prismatic OSINT EU Institutions](@/apps/prismatic-osint-eu-institutions.md)** -- EU data adapters registered in the unified source catalog
- **[Prismatic OSINT Network](@/apps/prismatic-osint-network.md)** -- Network intelligence adapters for [attack surface](@/glossary/attack-surface.md) discovery

## Related Components

- [Prismatic Czech Autocrawler](@/apps/prismatic-czech-autocrawler.md) -- Czech registry adapters consuming the source [protocol](@/glossary/protocol.md)
- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- [ETS](@/glossary/ets.md)-backed source registry with sub-millisecond lookups
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) -- [EASM](@/glossary/easm.md) consuming multi-source intelligence for [security rating](@/glossary/security-rating.md)

## Related Agents

- [Cross Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Cross-domain intelligence synthesis leveraging source diversity
- [Business Financial Intelligence Specialist](@/agents/business-financial-intelligence-specialist.md) -- Business source selection and analysis coordination
- [Crawler Development Specialist](@/agents/crawler-development-specialist.md) -- Source adapter development and maintenance

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source evidence fusion and deduplication
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Source independence and signal plurality enforcement
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Source health monitoring and availability tracking
