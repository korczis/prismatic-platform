+++
title = "OpenCorporates"
weight = 40
[extra]
icon = "building"
color = "cyan"
category = "global"
type = "company"
module = "OpenCorporates"
source_type = "company"
description = "Global company data aggregator - the largest open database of companies with 200M+ entities across 140+ jurisdictions"
has_api = true
url = "https://opencorporates.com"
rate_limit = "Free: 200 req/day, API plans from $500/mo"
capabilities = ["Company Search", "Officer Lookup", "Jurisdiction Coverage", "Corporate Relationships", "Filing History", "Bulk Data Access"]
+++

## Overview

OpenCorporates is the largest open database of companies in the world, aggregating official corporate [registry](@/glossary/registry-otp.md) data from over 140 jurisdictions into a single searchable platform. With records on over 200 million companies and 300 million officer appointments, OpenCorporates provides a unified interface to discover corporate entities, their directors, and corporate structures across countries. Data is sourced directly from official government registries and updated regularly.

For [OSINT](@/glossary/osint.md) investigators, OpenCorporates is the go-to source for cross-jurisdictional corporate research. It enables analysts to trace corporate structures across borders, identify common directors between entities in different countries, and discover shell company networks that span multiple jurisdictions.

## Key Features

- Unified search across 140+ company registries worldwide
- Officer (director) search with cross-jurisdictional matching
- Corporate relationship mapping and subsidiary identification
- Regular data updates from official government sources

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Company Details** | Name, registration number, jurisdiction, status, incorporation date |
| **Registered Address** | Official registered address and business addresses |
| **Officers/Directors** | Names, roles, appointment and resignation dates |
| **Company Type** | Legal form (limited, LLC, AG, s.r.o., etc.) |
| **Filing History** | Annual returns, accounts, and other filed documents |
| **Corporate Links** | Parent companies, subsidiaries, and branch offices |

## API Access

OpenCorporates provides a [REST API](@/glossary/rest-api.md) at `https://api.opencorporates.com/v0.4/` with JSON responses. The free tier allows 200 API calls per day with basic company and officer search. Paid API plans start at approximately $500/month and include higher quotas, bulk data access, reconciliation endpoints, and advanced features. Authentication uses API token. Enterprise data licensing provides full jurisdiction data dumps for offline analysis.

## Use Cases

- Cross-jurisdictional corporate due diligence and KYC verification
- Identifying common directors across entities in different countries
- Tracing corporate structures and beneficial ownership chains
- Detecting shell company networks used for money laundering or fraud
- Verifying the existence and status of foreign business partners

## Integration

Prismatic Platform integrates OpenCorporates as the primary global corporate intelligence source. When investigating entities, the platform first checks Czech registries (ARES, Justice.cz) for domestic companies, then expands to OpenCorporates for international corporate links. Officer data is cross-referenced with sanctions lists and PEP databases. The adapter supports bulk reconciliation for matching internal entity lists against the OpenCorporates database.

## Related Sources

- [ARES](/osint/ares/) - Czech business registry for domestic entity data
- [Companies House](/osint/companies-house/) - UK company registry
- [SEC EDGAR](/osint/sec-edgar/) - US corporate filings
- [Crunchbase](/osint/crunchbase/) - Business and startup intelligence
- [Justice.cz](/osint/justice-cz/) - Czech Commercial Register
