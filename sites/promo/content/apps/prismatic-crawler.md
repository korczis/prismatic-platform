+++
title = "Prismatic Crawler"
weight = 17
[extra]
icon = "globe"
color = "teal"
description = "Web crawling infrastructure with rate limiting, politeness, and data extraction"
category = "Intelligence"
files = "410"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Crawler provides the platform's web crawling and data extraction infrastructure. It powers the automated data collection from Czech government registries, [OSINT](@/glossary/osint.md) web sources, and target websites for the [Prismatic Perimeter](/apps/prismatic-perimeter/) [attack surface](@/glossary/attack-surface.md) discovery and [HAWKEYE](/apps/prismatic-hawkeye/) visitor intelligence systems.

The crawler implements strict politeness policies, respects robots.txt, enforces rate limits per domain, and manages a supervised pool of concurrent crawl workers. It is designed for intelligence gathering, not mass scraping -- quality and accuracy of extracted data take priority over volume.

## Key Features

### Crawl Orchestration

```elixir
# Start a crawl job for a target domain
{:ok, job} = PrismaticCrawler.crawl("example.com",
  depth: 3,
  max_pages: 500,
  rate_limit: {1, :second},   # 1 request per second
  respect_robots: true,
  follow_external: false,
  extractors: [:links, :emails, :technologies, :metadata]
)
# => %{job_id: "crawl_abc123", status: :running, pages_crawled: 0}

# Monitor crawl progress
{:ok, status} = PrismaticCrawler.status(job.job_id)
# => %{status: :running, pages_crawled: 127, pages_queued: 373, errors: 2}

# Get crawl results
{:ok, results} = PrismaticCrawler.results(job.job_id)
# => %{
#   pages: [%{url: "...", status: 200, title: "...", links: [...]}],
#   discovered_emails: ["contact@example.com"],
#   technologies: ["nginx", "WordPress", "PHP 8.1"],
#   external_links: ["https://cdn.example.com", ...],
#   sitemap: %{...}
# }

# Stop a running crawl
:ok = PrismaticCrawler.stop(job.job_id)
```

### Registry Crawlers

Specialized crawlers for Czech government registries where structured APIs are unavailable.

```elixir
# Czech registry crawlers
defmodule PrismaticCrawler.Registries.JusticeCz do
  @moduledoc "Crawler for the Czech Commercial Register (or.justice.cz)"

  def crawl_company(ico) do
    PrismaticCrawler.crawl_structured("https://or.justice.cz", %{
      entry_point: "/ias/ui/rejstrik-firma.vysledky?subjektId=#{ico}",
      extractors: [
        {:table, selector: ".company-details", fields: @company_fields},
        {:table, selector: ".statutory-bodies", fields: @statutory_fields},
        {:links, selector: ".filing-collection a", follow: true}
      ],
      rate_limit: {1, :second}
    })
  end
end

# Similar crawlers exist for RZP, VR.cz, etc.
```

### Data Extraction

```elixir
# Configure custom extractors
defmodule PrismaticCrawler.Extractors.TechnologyDetector do
  @behaviour PrismaticCrawler.Extractor

  def extract(html, url) do
    %{
      server: extract_server_header(html),
      frameworks: detect_frameworks(html),
      javascript_libs: detect_js_libraries(html),
      cms: detect_cms(html),
      analytics: detect_analytics(html),
      cdn: detect_cdn(url)
    }
  end
end

# Meta extraction
defmodule PrismaticCrawler.Extractors.MetadataExtractor do
  @behaviour PrismaticCrawler.Extractor

  def extract(html, _url) do
    %{
      title: extract_title(html),
      description: extract_meta("description", html),
      keywords: extract_meta("keywords", html),
      og_tags: extract_og_tags(html),
      structured_data: extract_json_ld(html)
    }
  end
end
```

### Politeness Controls

```elixir
# Crawl configuration with strict politeness
config :prismatic_crawler,
  global_rate_limit: {10, :second},       # Max 10 req/sec globally
  per_domain_rate_limit: {1, :second},    # Max 1 req/sec per domain
  respect_robots_txt: true,               # Always honor robots.txt
  respect_crawl_delay: true,              # Honor Crawl-delay directive
  user_agent: "PrismaticBot/1.0 (+https://prismatic.fly.dev/bot)",
  max_concurrent_domains: 5,              # Max 5 domains simultaneously
  request_timeout: 30_000,                # 30 second timeout
  retry_on_failure: true,
  max_retries: 3,
  backoff_strategy: :exponential
```

## Architecture

```
PrismaticCrawler
├── Orchestrator      # Job management and scheduling
├── WorkerPool        # Supervised crawl workers (poolboy)
├── Queue             # URL frontier with priority queue
├── PolitenessEngine  # Rate limiting, robots.txt, Crawl-delay
├── Extractors        # Pluggable data extraction modules
│   ├── LinkExtractor
│   ├── TechnologyDetector
│   ├── MetadataExtractor
│   ├── EmailExtractor
│   └── FormExtractor
├── Registries        # Specialized Czech registry crawlers
│   ├── JusticeCz
│   ├── Rzp
│   ├── VrCz
│   └── InsolvencniRejstrik
├── Cache             # Crawl result caching
└── Storage           # Persistent crawl data storage
```

### Worker Pool

```
Orchestrator → Queue (URL Frontier)
                   ↓
          WorkerPool (10 workers)
          ↓    ↓    ↓    ↓    ↓
        W1   W2   W3   W4   W5 ...
          ↓    ↓    ↓    ↓    ↓
    PolitenessEngine (rate limiting)
          ↓
    HTTP Client → Target
          ↓
    Extractors → Results
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Attack surface discovery crawling |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | OSINT data collection |
| [Prismatic Cache](/apps/prismatic-cache/) | Crawl result caching |
| [Prismatic Storage](/apps/prismatic-storage/) | Crawl data persistence |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Crawl [metrics](@/glossary/metrics.md) and monitoring |

## Integration Points

### Perimeter Discovery

The crawler feeds into the [Prismatic Perimeter](/apps/prismatic-perimeter/) [EASM](@/glossary/easm.md) pipeline for web-based asset discovery, complementing data from [Shodan](/osint/shodan/), [Censys](/osint/censys/), and [crt.sh](/osint/crtsh/).

### Czech Registry Intelligence

Specialized crawlers extract structured data from Czech registries ([ARES](/osint/ares/), [Justice.cz](/osint/justice-cz/), [RZP](/osint/rzp/), [VR.cz](/osint/vr-cz/), [Insolvency Register](/osint/insolvencni-rejstrik/)) for the intelligence pipeline.

## Related Agents

- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages crawler infrastructure for competitive intelligence gathering
- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures crawler extractors follow consistent pluggable patterns
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews worker pool architecture and politeness control design

## Related Capabilities

- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous crawl job health and throughput monitoring
- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Automatic retry, circuit breaker, and fallback for crawl failures
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Crawled data feeds into multi-source intelligence fusion pipeline

## Production Status

**Status**: Production Core
**Concurrent Workers**: 10 (configurable)
**Politeness**: robots.txt + per-domain [rate limiting](@/glossary/rate-limiting.md)
**[Registry](@/glossary/registry-otp.md) Crawlers**: 5 Czech registries supported
**Data Extraction**: 5 pluggable extractor modules
**Crawl History**: Full history retained for trend analysis
