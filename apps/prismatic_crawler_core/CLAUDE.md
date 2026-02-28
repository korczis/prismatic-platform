# CLAUDE.md - Prismatic Crawler Core

## Overview

`prismatic_crawler_core` provides the foundation for web crawling operations, including URL management, rate limiting, politeness policies, and content extraction.

## Purpose

- **URL Management** - Queue, deduplication, prioritization
- **Rate Limiting** - Per-domain throttling
- **Politeness** - robots.txt compliance
- **Content Extraction** - HTML parsing, data extraction
- **Link Discovery** - Recursive crawling support

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticCrawlerCore` | Main API |
| `PrismaticCrawlerCore.Queue` | URL queue management |
| `PrismaticCrawlerCore.Fetcher` | HTTP request handling |
| `PrismaticCrawlerCore.Parser` | Content parsing |
| `PrismaticCrawlerCore.RateLimiter` | Throttling |

## Usage

```elixir
# Start crawler
{:ok, crawler} = PrismaticCrawlerCore.start_link(
  start_urls: ["https://example.com"],
  max_depth: 3,
  rate_limit: {10, :second}
)

# Process results
PrismaticCrawlerCore.stream(crawler)
|> Enum.each(fn %{url: url, body: body} ->
  process_page(url, body)
end)

# Manual fetch
{:ok, response} = PrismaticCrawlerCore.fetch("https://example.com/page")
```

## Politeness Features

- robots.txt parsing and compliance
- Configurable crawl delay
- Per-domain rate limiting
- User-Agent identification

## Dependencies

- `prismatic_core` - Core utilities
- `req` - HTTP client
- `floki` - HTML parsing

## Configuration

```elixir
config :prismatic_crawler_core,
  user_agent: "PrismaticBot/1.0",
  default_delay: 1000,
  max_concurrent: 10,
  respect_robots: true
```

## Testing

```bash
cd apps/prismatic_crawler_core
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
