---
name: web-crawler
description: Build or extend an ethical web crawler/scraper on prismatic_crawler_core - robots.txt compliance, per-domain rate limiting, Floki extraction rules. Use when adding a new scraped source, not for querying existing OSINT providers (use investigate).
argument-hint: <target-url> [--source=czech-registry|podnikatel|custom]
allowed-tools: Agent, WebFetch, Read, Write, Edit, Bash
version: 2.0.0
category: intelligence
---

## Web Crawler Development

Assists with building or extending scrapers on top of the platform's real crawling
infrastructure: `prismatic_crawler_core` (foundation - queue, rate limiter, robots.txt, HTML
parsing) and `prismatic_crawler` (Czech registry crawlers, Podnikatel.cz business directory).

## Design Principles (non-negotiable)

1. **robots.txt compliance is not optional.** `prismatic_crawler_core` parses and enforces
   robots.txt via `PrismaticCrawlerCore.RateLimiter`; do not write a scraper that bypasses it.
2. **Per-domain rate limiting, not a single global sleep.** Different registries have different
   tolerances - see the table below. A shared naive delay either wastes time on lenient sources
   or gets you blocked on strict ones.
3. **A parse failure returns `{:error, reason}`, never `{:ok, []}`.** If a selector stops
   matching because the target site changed its markup, that must surface as an extraction
   error - an empty result list is indistinguishable from "the page legitimately has no
   entries," and silently treating a broken scraper as a clean zero-result page is exactly the
   failure mode that causes bad downstream decisions.
4. **Every extracted record keeps `source`, `extracted_at`, and a `confidence_score`.** See
   `PrismaticCrawler.Normalizer.normalize_company_data/2` for the pattern - normalized output
   still carries `raw_data` for debugging and provenance.

## Known Rate Limits (registry-specific)

| Registry | Rate limit | Notes |
|----------|-----------|-------|
| ARES | 1000ms | High priority, authoritative |
| Justice.cz / Commercial Register | 2000ms | Official |
| ČÚZK (cadastre) | 3000ms | Authoritative, slowest tolerance |
| ISIR (insolvency) | 2500ms | Official |
| Podnikatel.cz | ~650ms observed p50 | Business directory, paginated |

Enforced via `ExRated` token buckets keyed per registry - see
`apps/prismatic_crawler/CLAUDE.md` ("Rate Limiting & Circuit Breakers") for the implementation
pattern before adding a new source.

## Building a New Scraper

1. **Check robots.txt and identify politely.** `prismatic_crawler_core` sets
   `User-Agent: PrismaticBot/1.0` by default (`prismatic_crawler` uses
   `PrismaticCrawler/1.0 Business Intelligence (+github link)`) - don't spoof a browser UA to
   dodge blocking; that is the anti-detection theater this platform explicitly does not do.
2. **Define extraction rules declaratively** (Floki-based, see
   `PrismaticCrawler.Extractor`/`PrismaticCrawlerCore.Parser`):
   ```elixir
   rules = %{
     name: {:css, ".company-title a", :text},
     ico: {:css, ".company-ico", :text},
     detail_url: {:css, ".company-title a", {:attr, "href"}}
   }
   ```
3. **Add retry with backoff for transient failures only** (429/502/503/504) - do not retry on
   4xx client errors other than 429, and do not retry indefinitely.
4. **Persist crawl state** so long-running or paginated crawls survive a crash -
   `PrismaticCrawler.StateManager` backs sessions with ETS + periodic disk backup.
5. **Wire circuit breaking** for a source once it starts failing repeatedly, instead of hammering
   a struggling upstream.

## Basic Usage

```elixir
{:ok, crawler} = PrismaticCrawlerCore.start_link(
  start_urls: ["https://example.com"],
  max_depth: 3,
  rate_limit: {10, :second}
)

PrismaticCrawlerCore.stream(crawler)
|> Enum.each(fn %{url: url, body: body} -> process_page(url, body) end)
```

```bash
cd apps/prismatic_crawler_core && mix test
```

## Related Skills

- `/investigate` - Query already-integrated OSINT sources; don't build a new crawler for that
- `/person-investigate` - Consumes Czech registry crawler output for person due diligence

## Key Paths

- **Foundation**: `apps/prismatic_crawler_core/` (queue, rate limiter, robots.txt, parser)
- **Czech registries + Podnikatel.cz**: `apps/prismatic_crawler/`
- **Architecture reference**: `apps/prismatic_crawler/CLAUDE.md`, `apps/prismatic_crawler_core/CLAUDE.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
