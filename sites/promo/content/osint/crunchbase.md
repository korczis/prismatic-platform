+++
title = "Crunchbase"
weight = 41
[extra]
icon = "building"
color = "cyan"
category = "global"
type = "company"
module = "Crunchbase"
source_type = "company"
description = "Business and startup intelligence - funding rounds, acquisitions, key personnel, and company profiles"
has_api = true
url = "https://www.crunchbase.com"
rate_limit = "Basic: limited, Pro: $49/mo, Enterprise: custom"
capabilities = ["Company Profiles", "Funding Rounds", "Acquisition Tracking", "People Search", "Industry Analysis", "Investment Chains"]
+++

## Overview

Crunchbase is the leading platform for business and startup intelligence, tracking information on over 2 million companies, 1 million funding rounds, and 700,000 key personnel. Originally a community-curated database, Crunchbase now combines user contributions with AI-powered data collection and partnerships with venture capital firms, accelerators, and news organizations. It provides the most comprehensive view of the startup and technology investment ecosystem.

For [OSINT](@/glossary/osint.md) analysts, Crunchbase reveals the financial backing, leadership, acquisition history, and competitive landscape of technology companies and startups. This intelligence is valuable for understanding the power dynamics, financial health, and strategic direction of investigated entities.

## Key Features

- Comprehensive funding round tracking with investor identification
- Acquisition and merger history with deal terms
- Key personnel profiles with career histories
- Industry and technology categorization for competitive analysis

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Company Profile** | Description, founding date, headquarters, employee count, website |
| **Funding Rounds** | Round type, amount, date, lead investors, valuation |
| **Investors** | VC firms, angels, corporate investors with portfolio data |
| **Key People** | Founders, executives, board members with career histories |
| **Acquisitions** | Buyer, target, price, date, acquisition type |
| **IPO Data** | IPO date, stock symbol, valuation, exchange |

## API Access

Crunchbase provides a [REST API](@/glossary/rest-api.md) at `https://api.crunchbase.com/api/v4/` with JSON responses. The Basic API (free) provides limited access with restricted fields. Crunchbase Pro ($49/month) includes enhanced search and data access. Enterprise API plans provide full programmatic access with bulk data downloads, advanced filtering, and higher rate limits. Authentication uses API key. The API supports entity search, autocomplete, and relationship queries.

## Use Cases

- Investigating the financial backing and investor networks behind companies
- Identifying M&A activity and corporate restructuring patterns
- Researching key personnel and their connections to other entities
- Mapping the competitive landscape in specific technology sectors
- Due diligence on potential business partners or acquisition targets

## Integration

Prismatic Platform integrates Crunchbase as a business intelligence enrichment source. Company profiles from ARES and OpenCorporates are augmented with Crunchbase funding data, investor networks, and key personnel information. The adapter provides automated enrichment for technology companies, linking Crunchbase profiles to the platform's unified entity model and flagging notable funding events or acquisitions.

## Related Sources

- [OpenCorporates](/osint/open-corporates/) - Global company [registry](@/glossary/registry-otp.md) data
- [SEC EDGAR](/osint/sec-edgar/) - US corporate filings and financial data
- [Companies House](/osint/companies-house/) - UK company registry
- [ARES](/osint/ares/) - Czech business registry
- [Hunter.io](/osint/hunter-io/) - Email finding for Crunchbase contacts
