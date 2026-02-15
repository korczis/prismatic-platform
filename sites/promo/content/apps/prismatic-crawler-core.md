+++
title = "Prismatic Crawler Core"
weight = 41
[extra]
icon = "arrow-path"
color = "teal"
description = "Web crawling engine with rate limiting, politeness, and structured extraction"
category = "Collection"
files = "230"
status = "Production"
+++

## Overview

Prismatic Crawler Core is the platform's web crawling engine, providing HTTP-based data collection with comprehensive [rate limiting](@/glossary/rate-limiting.md), robots.txt compliance, and structured content extraction. It manages prioritized crawl queues, handles authentication for protected resources, respects politeness policies, and extracts structured data from HTML pages using configurable CSS and XPath selectors.

The crawler serves as the foundational collection mechanism for several platform subsystems. [OSINT monitoring](/apps/prismatic-osint-monitoring/) uses it to periodically check web-accessible intelligence sources. The [Czech autocrawler](/apps/prismatic-czech-autocrawler/) leverages its extraction capabilities for [registry](@/glossary/registry-otp.md) data collection. [Prismatic Perimeter](/apps/prismatic-perimeter/) relies on it for web technology fingerprinting and content analysis during [attack surface](@/glossary/attack-surface.md) discovery.

Resilience is a core design principle. The crawler implements retry with exponential backoff, proxy rotation with health checking, [circuit breakers](@/glossary/circuit-breaker.md) for persistently failing domains, and a dead letter queue for pages that cannot be successfully fetched after all retry attempts. This ensures that transient failures do not prevent data collection while persistent failures are surfaced for operator attention. The architecture follows [OTP](@/glossary/otp.md) supervision patterns with a configurable fetcher pool, per-domain rate limiting enforced through token bucket counters stored in [ETS](@/glossary/ets.md), and content extraction through pluggable CSS, XPath, JSON-LD, and microdata parsers.

## Architecture

```
Seed URLs --> Queue Manager --> Fetcher Pool --> Parser --> Extractor --> Storage
                |                |              |          |
          Priority/Dedup   Rate Limiter     Encoding    CSS/XPath
          Domain Queue     Robots.txt       Detection   JSON-LD
          Depth Control    Proxy Rotation   HTML Parse  Microdata
                |                |              |
          Dead Letter      Circuit Breaker  Schema Map
```

The fetcher pool uses a configurable number of worker processes managed under a pool [supervisor](@/glossary/supervisor.md), with each worker handling one HTTP request at a time. Per-domain rate limiting is enforced through token bucket counters preventing any single crawl job from overwhelming target servers.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCrawlerCore` | Public facade: `crawl/1`, `fetch/2`, `status/1`, `dead_letters/1` |
| `PrismaticCrawlerCore.Application` | OTP application entry point and supervisor |
| `PrismaticCrawlerCore.CrawlCoordinator` | Crawl job orchestration and worker dispatch |
| `PrismaticCrawlerCore.CrawlStrategy` | Configurable crawl strategies (breadth-first, depth-first, priority) |
| `PrismaticCrawlerCore.CrawlerBehaviour` | Behaviour definition for pluggable crawler implementations |
| `PrismaticCrawlerCore.ArtifactSerializer` | Crawl result serialization for storage and cross-system transfer |
| `PrismaticCrawlerCore.GraphBuilder` | Link graph construction from crawled page relationships |
| `PrismaticCrawlerCore.RecursionLimiter` | Depth and breadth limiting to prevent infinite crawl expansion |
| `PrismaticCrawlerCore.RevolutionaryPatterns` | Advanced crawl patterns for dynamic content discovery |

## Configuration

```elixir
config :prismatic_crawler_core,
  fetcher_pool_size: 10,
  per_domain_rate_limit: {1, :second},
  global_rate_limit: {10, :second},
  respect_robots_txt: true,
  max_depth: 5,
  request_timeout: 30_000,
  retry_attempts: 3,
  backoff_strategy: :exponential,
  proxy_rotation: false,
  user_agent: "PrismaticBot/1.0 (+https://prismatic.fly.dev/bot)"
```

Configuration controls pool size, rate limiting at both domain and global levels, robots.txt compliance, maximum crawl depth, request timeouts, retry behavior, and user agent identification. Proxy rotation can be enabled for distributed crawling through rotating proxy pools.

## API Reference

```elixir
# Start a crawl job with structured extraction
{:ok, job} = PrismaticCrawlerCore.crawl(%{
  seed_urls: ["https://example.com"],
  max_depth: 3,
  selectors: %{title: "h1", content: "article", links: "a[href]"},
  rate_limit: {1, :second}
})

# Check crawl progress
{:ok, status} = PrismaticCrawlerCore.status(job.id)
# => %{pages_crawled: 145, pages_queued: 302, errors: 3, elapsed: "2m 34s"}

# Fetch a single page with extraction
{:ok, result} = PrismaticCrawlerCore.fetch("https://example.com/page",
  selectors: %{title: "h1", meta: "meta[name=description]"},
  follow_redirects: true)

# List dead letter queue entries for review
{:ok, failed} = PrismaticCrawlerCore.dead_letters(job.id)
```

## Testing

Crawl coordination tests verify correct worker dispatch, rate limiting enforcement, and depth control. Extraction tests validate CSS selector and XPath parsing against known HTML fixtures. Resilience tests verify retry behavior, circuit breaker state transitions, and dead letter queue management.

Integration tests exercise the full crawl pipeline from seed URL through page fetch, parsing, extraction, and storage. Property-based tests use StreamData generators to produce random URL patterns and extraction selectors, verifying that the pipeline handles all valid inputs without crashes.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic OSINT Monitoring](/apps/prismatic-osint-monitoring/) | Scheduled web checks for monitored entities |
| [Prismatic Czech Autocrawler](/apps/prismatic-czech-autocrawler/) | Registry crawling built on Crawler Core primitives |
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Web content analysis during attack surface discovery |
| [Prismatic Storage](/apps/prismatic-storage/) | Extracted data persisted through the storage layer |
| [Prismatic Browser](/apps/prismatic-browser/) | Headless browser for JavaScript-rendered pages |
| [Prismatic Crawler](/apps/prismatic-crawler/) | Higher-level crawl orchestration and job management |

## NABLA Compliance

| NABLA Axiom | Crawler Core Enforcement | Implementation |
|-------------|------------------------|----------------|
| Provenance Mandatory | Every crawled page carries source URL, timestamp, and HTTP metadata | Crawl results include full request/response provenance |
| Time Decay | Crawl freshness timestamps enable stale data detection | Each extraction result carries fetch timestamp |
| Unknown Valid | Failed pages and partial extractions explicitly tracked | Dead letter queue surfaces failures rather than silently discarding |

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Single page fetch | 200ms-3s | Depends on target server response time |
| CSS extraction | < 10ms | Per page after HTML parsing |
| Rate limiter check | < 0.1ms | ETS token bucket lookup |
| Queue management | < 1ms | Priority queue operations |

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 256 MB | 512 MB |
| CPU | 2 cores | 4 cores |

[Telemetry](@/glossary/telemetry.md) events: `[:prismatic, :crawler_core, :fetch]`, `[:prismatic, :crawler_core, :extract]`, `[:prismatic, :crawler_core, :dead_letter]`. Metrics include pages per second, error rate, and queue depth.

## Related Resources

- [Prismatic Browser](/apps/prismatic-browser/) -- Headless browser for JavaScript-rendered pages
- [Prismatic Crawler](/apps/prismatic-crawler/) -- Higher-level crawl orchestration and job management
- [Prismatic Compression](/apps/prismatic-compression/) -- Response decompression for crawled content
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages crawler infrastructure for competitive intelligence collection
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures crawler extractors follow consistent adapter patterns
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews crawler pipeline architecture for resilience and scalability
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous monitoring of crawl job health and throughput metrics
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Automatic recovery from crawler failures via circuit breakers and retry
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Crawl performance metrics emitted through the telemetry pipeline
