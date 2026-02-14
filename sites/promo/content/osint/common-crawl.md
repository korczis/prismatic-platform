+++
title = "Common Crawl"
weight = 63
[extra]
category = "global"
type = "domain"
module = "CommonCrawl"
description = "Open repository of petabyte-scale web crawl data for domain intelligence and content analysis"
has_api = true
url = "https://commoncrawl.org"
rate_limit = "S3 access: AWS rate limits apply; Index API: reasonable use"
capabilities = ["Domain Discovery", "URL Indexing", "Content Analysis", "Historical Snapshots", "Link Graph", "Technology Detection", "Subdomain Enumeration"]
+++

## Overview

Common Crawl is a non-profit organization that maintains an open repository of web crawl data, freely accessible to anyone. The corpus contains petabytes of web content collected over more than a decade, with monthly crawls capturing billions of pages. Each crawl includes raw page content (WARC), metadata (WAT), and extracted text (WET), all stored on Amazon S3 for public access.

For [OSINT](@/glossary/osint.md) purposes, Common Crawl provides massive-scale domain intelligence without requiring active scanning. Analysts can discover subdomains, map website technology stacks, find exposed content, and analyze link relationships -- all from passive crawl data. The columnar index enables efficient searching by domain, URL pattern, or content type without downloading the full dataset.

Within Prismatic, Common Crawl serves as a passive domain reconnaissance source, complementing active scanners like [Shodan](@/osint/shodan.md) and [Censys](@/osint/censys.md) with historical web content intelligence.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **URL Index** | Searchable index of all crawled URLs with metadata |
| **WARC Records** | Raw HTTP responses including headers and body |
| **WAT Metadata** | Parsed metadata: links, headers, server info |
| **WET Text** | Extracted plain text from HTML pages |
| **Link Graph** | Domain-level and page-level link relationships |
| **Subdomain Data** | All observed subdomains for a domain |
| **Technology Fingerprints** | Server headers, meta tags, script references |
| **Content Types** | MIME type distribution across a domain |

### Index Record Fields

| Field | Description |
|-------|-------------|
| **urlkey** | SURT-formatted URL (reversed domain) |
| **timestamp** | Crawl timestamp |
| **url** | Original URL |
| **mime** | Content MIME type |
| **status** | HTTP response status code |
| **digest** | Content digest for deduplication |
| **length** | Response length in bytes |
| **offset/filename** | Location in WARC file on S3 |

## Use Cases

### Passive Domain Reconnaissance
- Enumerate subdomains without active scanning
- Discover hidden pages and directories
- Find exposed configuration files, backups, or sensitive content
- Map URL structure and site architecture

### Technology Intelligence
- Identify web technologies via server headers and page content
- Track technology adoption and migration over time
- Find instances of vulnerable software versions
- Compare technology stacks across competitors

### Content Analysis
- Monitor web content changes over time
- Detect brand impersonation and phishing sites
- Extract contact information and organizational data
- Analyze link relationships between domains

## Integration

```elixir
# Search the Common Crawl index for a domain
{:ok, results} = CommonCrawl.search("example.com/*", crawl: "CC-MAIN-2025-04")
# => [
#   %{url: "https://example.com/", status: 200, mime: "text/html", timestamp: "20250115"},
#   %{url: "https://example.com/about", status: 200, mime: "text/html", timestamp: "20250115"},
#   %{url: "https://api.example.com/v1/docs", status: 200, mime: "text/html", timestamp: "20250114"}
# ]

# Enumerate subdomains from crawl data
{:ok, subdomains} = CommonCrawl.subdomains("example.com")
# => ["www", "api", "staging", "mail", "cdn", "dev"]

# Fetch a specific WARC record
{:ok, record} = CommonCrawl.fetch_record(offset: 12345, filename: "crawl-data/...", length: 8192)

# Get crawl statistics for a domain
{:ok, stats} = CommonCrawl.domain_stats("example.com")
# => %{total_urls: 15420, subdomains: 12, content_types: %{"text/html" => 14000, "application/json" => 1420}}

# Search across multiple crawls for historical data
{:ok, history} = CommonCrawl.historical("example.com/robots.txt", crawls: :last_12)
```

### Passive Reconnaissance Pipeline

```elixir
defmodule PrismaticPerimeter.Recon.PassiveDomainDiscovery do
  @moduledoc """
  Passive domain reconnaissance using Common Crawl data
  combined with certificate transparency logs.
  """

  def discover_attack_surface(domain) do
    with {:ok, cc_subdomains} <- CommonCrawl.subdomains(domain),
         {:ok, ct_subdomains} <- Crtsh.subdomains(domain),
         {:ok, dns_records} <- DnsDumpster.search(domain) do
      all_subdomains = Enum.uniq(cc_subdomains ++ ct_subdomains)

      {:ok, %{
        domain: domain,
        subdomains: all_subdomains,
        total_discovered: length(all_subdomains),
        sources: %{common_crawl: length(cc_subdomains), ct_logs: length(ct_subdomains)},
        dns_records: dns_records,
        technology_stack: extract_technologies(cc_subdomains, domain)
      }}
    end
  end
end
```

## API Tiers

| Access Method | Cost | Features |
|---------------|------|----------|
| Index API | Free | URL search, metadata, pagination |
| S3 Direct | Free (egress costs) | Full WARC/WAT/WET record access |
| Athena SQL | AWS costs | SQL queries over columnar index |
| Local Download | Storage costs | Full dataset download for offline analysis |

## Related Sources

- [Wayback Machine](@/osint/wayback-machine.md) - Historical web page snapshots
- [crt.sh](@/osint/crtsh.md) - [Certificate transparency](@/glossary/certificate-transparency.md) subdomain discovery
- [DNSDumpster](@/osint/dnsdumpster.md) - DNS reconnaissance
- [BuiltWith](@/osint/builtwith.md) - Technology profiling
- [PassiveTotal](@/osint/passivetotal.md) - Passive DNS intelligence

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Passive domain intelligence in [attack surface](@/glossary/attack-surface.md) mapping
