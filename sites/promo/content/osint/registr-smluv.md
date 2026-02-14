+++
title = "Registr smluv"
weight = 10
[extra]
icon = "document-text"
color = "blue"
category = "czech"
type = "company"
module = "RegistrSmluv"
source_type = "company"
description = "Czech Contract Registry - mandatory publication of public-sector contracts above CZK 50,000"
has_api = true
url = "https://smlouvy.gov.cz"
rate_limit = "No official limit, recommended 1 req/sec"
capabilities = ["Contract Search", "Counterparty Lookup", "Contract Value Analysis", "Public Spending Tracking", "ICO Cross-Reference", "Full-Text Search"]
+++

## Overview

Registr smluv (Czech Contract [Registry](@/glossary/registry-otp.md)) is a legally mandated public database where Czech state bodies, municipalities, state-owned enterprises, and other public entities must publish contracts valued above CZK 50,000. Established by Act No. 340/2015 Sb., contracts that are not published within 30 days are considered void. This makes it one of the most complete sources of public-sector financial relationships in the Czech Republic.

For [OSINT](@/glossary/osint.md) investigations, the registry reveals business relationships between private companies and state entities, contract values, counterparty networks, and patterns of public spending.

## Key Features

- Full-text search across all published contract documents
- Machine-readable metadata including parties, values, and dates
- Historical archive of all contracts since July 2016
- Automatic cross-referencing with ARES via ICO identifiers

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Contract Parties** | Full identification of all signatories (name, ICO, address) |
| **Contract Value** | Total value and currency of each agreement |
| **Subject Matter** | Description of goods, services, or works contracted |
| **Contract Text** | Full-text PDF/document attachments of signed contracts |
| **Effective Dates** | Signing date, publication date, validity period |
| **Amendments** | Linked amendments and supplementary agreements |

## API Access

The registry provides an open data API at `https://smlouvy.gov.cz/api/v1/` with JSON responses. No authentication is required. The API supports full-text search, filtering by party ICO, date ranges, and contract values. [Rate limiting](@/glossary/rate-limiting.md) is not officially enforced, but responsible use at approximately 1 request per second is recommended.

## Use Cases

- Mapping government supplier networks and identifying dominant vendors
- Detecting potential conflicts of interest through counterparty analysis
- Tracking public spending patterns across ministries and municipalities
- Cross-referencing with beneficial ownership data from Justice.cz and VR.cz
- Identifying shell companies that repeatedly win public contracts

## Integration

Prismatic Platform integrates Registr smluv as a primary Czech financial intelligence source. Contract data is cross-referenced with ARES company records, Justice.cz beneficial ownership data, and the Public Procurement portal to build comprehensive supplier relationship graphs. The adapter supports bulk ICO lookups and temporal analysis of contracting patterns.

## Related Sources

- [ARES](/osint/ares/) - Czech business registry for company identification
- [Justice.cz](/osint/justice-cz/) - Commercial Register with beneficial owners
- [Hlidac statu](/osint/hlidac-statu/) - Government watchdog with contract analytics
- [Verejne zakazky](/osint/verejne-zakazky/) - Public procurement portal
- [CEDR](/osint/cedr/) - Central Register of Subsidies
