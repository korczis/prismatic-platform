+++
title = "Hlidac statu"
weight = 11
[extra]
icon = "scale"
color = "blue"
category = "czech"
type = "company"
module = "HlidacStatu"
source_type = "company"
description = "Czech Government Watchdog - aggregated analytics on public contracts, subsidies, and political connections"
has_api = true
url = "https://www.hlidacstatu.cz"
rate_limit = "API key required, 100 req/min"
capabilities = ["Contract Analytics", "Company Ratings", "Political Connection Mapping", "Subsidy Tracking", "Public Procurement Analysis", "Media Monitoring"]
+++

## Overview

Hlidac statu (Watchdog of the State) is the most comprehensive Czech civic-tech platform for monitoring government transparency. Founded by Michal Blaha, it aggregates data from dozens of public registries and applies analytics to expose patterns in public spending, political connections, and potential corruption. It processes millions of contracts, subsidies, and procurement records into actionable intelligence.

For [OSINT](@/glossary/osint.md) analysts, Hlidac statu provides pre-computed relationship graphs, risk ratings for government suppliers, and cross-referenced datasets that would otherwise require manual aggregation from multiple Czech registries.

## Key Features

- Automated risk scoring of companies doing business with the state
- Political connection detection linking companies to politicians and parties
- Cross-[registry](@/glossary/registry-otp.md) data aggregation (Registr smluv, CEDR, VZ, ARES, Justice.cz)
- Full-text search across millions of public contracts and documents

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Company Profile** | Aggregated view combining multiple registry sources |
| **Contract History** | All public contracts with value trends and counterparties |
| **Political Connections** | Links between company owners/directors and political figures |
| **Risk Rating** | Proprietary scoring based on transparency indicators |
| **Subsidy Data** | EU and national subsidies received by entities |
| **Media References** | News articles and media mentions for monitored entities |

## API Access

Hlidac statu provides a [REST API](@/glossary/rest-api.md) at `https://www.hlidacstatu.cz/api/v2/` requiring a free API key obtained through registration. The API covers contracts, companies, persons, datasets, and full-text search. Rate limits are approximately 100 requests per minute. Responses are JSON-formatted with pagination support.

## Use Cases

- Due diligence on companies bidding for government contracts
- Investigating political connections and potential conflicts of interest
- Monitoring changes in public spending patterns over time
- Identifying companies with disproportionate government contract wins
- Journalism and investigative reporting on public accountability

## Integration

Prismatic Platform uses Hlidac statu as an analytics enrichment layer on top of raw Czech registry data. Company profiles from ARES are augmented with Hlidac statu [risk score](@/glossary/risk-score.md)s, political connection graphs, and contract analytics. The adapter provides structured access to pre-computed intelligence that would otherwise require significant processing of raw registry data.

## Related Sources

- [Registr smluv](/osint/registr-smluv/) - Raw contract data that Hlidac statu analyzes
- [ARES](/osint/ares/) - Czech business registry for company identification
- [CEDR](/osint/cedr/) - Central Register of Subsidies
- [Verejne zakazky](/osint/verejne-zakazky/) - Public procurement portal
- [Justice.cz](/osint/justice-cz/) - Commercial Register with beneficial owners
