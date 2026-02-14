+++
title = "Wayback Machine"
weight = 45
[extra]
icon = "globe"
color = "cyan"
category = "global"
type = "domain"
module = "WaybackMachine"
source_type = "domain"
description = "Internet Archive historical snapshots - browse cached versions of websites dating back to 1996"
has_api = true
url = "https://web.archive.org"
rate_limit = "Free, public access, no official rate limit"
capabilities = ["Historical Snapshots", "URL Lookup", "Timestamp Search", "CDX API Search", "Bulk Availability", "Content Diffing"]
+++

## Overview

The Wayback Machine is a digital archive of the World Wide Web operated by the Internet Archive, a non-profit library. Since 1996, it has been capturing snapshots of web pages, accumulating over 850 billion web pages across hundreds of millions of websites. The Wayback Machine allows users to browse historical versions of any archived website, revealing content that has since been changed, deleted, or taken offline.

For [OSINT](@/glossary/osint.md) analysts, the Wayback Machine is an invaluable tool for historical research. It enables recovery of deleted web content, identification of changes in organizational messaging, discovery of previously published information that subjects attempted to remove, and tracking the evolution of web infrastructure over time.

## Key Features

- Massive archive of 850+ billion web pages dating back to 1996
- Temporal browsing showing how a website looked on any archived date
- CDX API for programmatic search of archived URLs and timestamps
- SavePageNow service for on-demand archiving of current pages

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Page Snapshots** | Full HTML captures of web pages at specific timestamps |
| **Capture Timeline** | All dates when a specific URL was archived |
| **HTTP Headers** | Response headers from the original server at capture time |
| **Linked Resources** | CSS, JavaScript, images, and other embedded resources |
| **URL Coverage** | All archived URLs under a given domain |
| **Content Changes** | Differences between snapshots over time |

## API Access

The Wayback Machine provides several API endpoints. The Availability API (`https://archive.org/wayback/available?url=`) checks if a URL has been archived. The CDX Server API (`https://web.archive.org/cdx/search/cdx`) provides programmatic access to the full URL index with filtering by URL pattern, date range, and MIME type. Both APIs are free and publicly accessible with no authentication required. The SavePageNow API enables on-demand archiving. No formal rate limits are published, but reasonable usage is expected.

## Use Cases

- Recovering deleted web content that subjects attempted to remove
- Tracking changes in organizational messaging and claims over time
- Discovering historical employee directories, contact pages, and organizational structures
- Finding previously exposed sensitive information (API keys, configurations)
- Establishing timelines of web presence for legal and investigative purposes

## Integration

Prismatic Platform integrates the Wayback Machine as a historical intelligence source. During investigations, the platform automatically queries the CDX API to discover archived versions of target websites and tracks content changes over time. Historical snapshots are analyzed for previously exposed email addresses, employee names, technology indicators, and sensitive information that may have been removed but remains relevant for intelligence gathering.

## Related Sources

- [SecurityTrails](/osint/securitytrails/) - Historical DNS data complementing web archives
- [BuiltWith](/osint/builtwith/) - Technology profiling for archived and current sites
- [Hunter.io](/osint/hunter-io/) - Email finding from current and historical pages
- [URLscan](/osint/urlscan/) - Current URL analysis and screenshot capture
- [DNSdumpster](/osint/dnsdumpster/) - Current DNS infrastructure mapping
