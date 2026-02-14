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

The crawler serves as the foundational collection mechanism for several platform subsystems. [OSINT monitoring](@/apps/prismatic-osint-monitoring.md) uses it to periodically check web-accessible intelligence sources. The [Czech autocrawler](@/apps/prismatic-czech-autocrawler.md) leverages its extraction capabilities for [registry](@/glossary/registry-otp.md) data collection. [Prismatic Perimeter](@/apps/prismatic-perimeter.md) relies on it for web technology fingerprinting and content analysis during [attack surface](@/glossary/attack-surface.md) discovery.

Resilience is a core design principle. The crawler implements retry with exponential backoff, proxy rotation with health checking, [circuit breakers](@/glossary/circuit-breaker.md) for persistently failing domains, and a dead letter queue for pages that cannot be successfully fetched after all retry attempts. This ensures that transient failures do not prevent data collection while persistent failures are surfaced for operator attention.

## Architecture

```
Seed URLs → Queue Manager → Fetcher Pool → Parser → Extractor → Storage
                ↓                ↓              ↓          ↓
          Priority/Dedup   Rate Limiter     Encoding    CSS/XPath
          Domain Queue     Robots.txt       Detection   JSON-LD
          Depth Control    Proxy Rotation   HTML Parse  Microdata
                ↓                ↓              ↓
          Dead Letter      Circuit Breaker  Schema Map
```

The architecture follows [OTP](@/glossary/otp.md) supervision patterns. The fetcher pool uses a configurable number of worker processes managed under a pool [supervisor](@/glossary/supervisor.md), with each worker handling one HTTP request at a time. Per-domain [rate limiting](@/glossary/rate-limiting.md) is enforced through token bucket counters stored in [ETS](@/glossary/ets.md), preventing any single crawl job from overwhelming target servers.

## Key Features

### Crawl Management
- Priority-based crawl queue with URL deduplication and depth control
- Per-domain rate limiting with configurable politeness delays
- Robots.txt parsing and full compliance enforcement
- Sitemap.xml discovery and automatic processing for seed generation

### Content Extraction
- CSS selector-based data extraction with nested result support
- XPath support for complex document structures and namespaced XML
- JSON-LD and microdata/microformat parsing for semantic data
- Automatic character encoding detection and conversion to UTF-8

### Resilience
- Retry with configurable exponential backoff and jitter
- Proxy rotation with health checking and automatic failover
- Circuit breaker for domains with persistent failure patterns
- Dead letter queue with failure categorization for operator review

## Usage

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
  follow_redirects: true
)

# List dead letter queue entries for review
{:ok, failed} = PrismaticCrawlerCore.dead_letters(job.id)
```

## Integration Points

- **[Prismatic OSINT Monitoring](@/apps/prismatic-osint-monitoring.md)** -- Scheduled web checks for monitored entities
- **[Prismatic Czech Autocrawler](@/apps/prismatic-czech-autocrawler.md)** -- Registry crawling built on Crawler Core primitives
- **[Prismatic Perimeter](@/apps/prismatic-perimeter.md)** -- Web content analysis during attack surface discovery
- **[Prismatic Storage](@/apps/prismatic-storage.md)** -- Extracted data persisted through the storage layer

## Related Components

- [Prismatic Browser](@/apps/prismatic-browser.md) -- Headless browser for JavaScript-rendered pages
- [Prismatic Crawler](@/apps/prismatic-crawler.md) -- Higher-level crawl orchestration and job management
- [Prismatic Compression](@/apps/prismatic-compression.md) -- Response decompression for crawled content

## Related Agents

- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages crawler infrastructure for competitive intelligence collection
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures crawler extractors follow consistent adapter patterns
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews crawler pipeline architecture for resilience and scalability

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous monitoring of crawl job health and throughput metrics
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Automatic recovery from crawler failures via circuit breakers and retry
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Crawl performance metrics emitted through the telemetry pipeline
