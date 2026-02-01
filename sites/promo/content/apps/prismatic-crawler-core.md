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

Prismatic Crawler Core is the platform's web crawling engine, providing HTTP-based data collection with rate limiting, robots.txt compliance, and structured content extraction. It manages crawl queues, handles authentication, respects politeness policies, and extracts structured data from HTML pages using configurable selectors.

## Key Features

### Crawl Management
- Priority-based crawl queue with deduplication
- Per-domain rate limiting and politeness delays
- Robots.txt parsing and compliance
- Sitemap.xml discovery and processing

### Content Extraction
- CSS selector-based data extraction
- XPath support for complex document structures
- JSON-LD and microdata parsing
- Automatic encoding detection and conversion

### Resilience
- Retry with exponential backoff
- Proxy rotation with health checking
- Circuit breaker for failing domains
- Dead letter queue for failed pages

## Architecture

```
Seed URLs → Queue Manager → Fetcher Pool → Parser → Extractor → Storage
                ↓                ↓              ↓          ↓
          Priority/Dedup   Rate Limit     Encoding    Selectors
          Domain Queue     Robots.txt     Detection   Patterns
```

## Usage

```elixir
# Start a crawl job
{:ok, job} = PrismaticCrawlerCore.crawl(%{
  seed_urls: ["https://example.com"],
  max_depth: 3,
  selectors: %{title: "h1", content: "article"},
  rate_limit: {1, :second}
})

# Check crawl status
{:ok, status} = PrismaticCrawlerCore.status(job.id)
# => %{pages_crawled: 145, pages_queued: 302, errors: 3}
```
