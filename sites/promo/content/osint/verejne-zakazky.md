+++
title = "Verejne zakazky"
weight = 17
[extra]
icon = "document-text"
color = "blue"
category = "czech"
type = "company"
module = "VerejneZakazky"
source_type = "registry"
description = "Czech Public Procurement portal - tenders, bids, contract awards, and procurement analytics"
has_api = true
url = "https://www.vestnikverejnychzakazek.cz"
rate_limit = "Open data, no official rate limit"
capabilities = ["Tender Search", "Contract Award Tracking", "Bidder Analysis", "Procurement Statistics", "ICO-Based Lookup", "Historical Procurement Data"]
+++

## Overview

Vestnik verejnych zakazek (Public Procurement Bulletin) is the official Czech public procurement portal operated by the Ministry for Regional Development. It publishes all public procurement notices required by Czech law (Act No. 134/2016 Sb.) and EU procurement directives, including tender announcements, qualification requirements, bid submissions, contract awards, and modifications. The portal also feeds into the EU TED (Tenders Electronic Daily) system for above-threshold procurements.

For [OSINT](@/glossary/osint.md) investigations, the procurement portal reveals competitive dynamics between bidders, pricing patterns, win rates of specific companies, and relationships between contracting authorities and their preferred suppliers.

## Key Features

- Complete lifecycle tracking from tender notice through contract award
- Bidder identification with submitted prices and evaluation scores
- Contracting authority profiles with historical procurement patterns
- Integration with EU TED for cross-border procurement intelligence

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Tender Notices** | Public contract opportunities with specifications and deadlines |
| **Bidder Information** | Companies that submitted bids, their prices, and evaluation |
| **Contract Awards** | Winning bidder, final price, award criteria and scoring |
| **Contracting Authority** | Issuing entity, contact details, procurement department |
| **Contract Modifications** | Amendments, price changes, scope modifications |
| **Cancellations** | Cancelled procedures with stated reasons |

## API Access

The portal provides open data through XML feeds and a structured data export service. Procurement data is also available through the Czech National Open Data Catalogue (data.gov.cz) in machine-readable formats. The ISVZ (Informacni system o verejnych zakazkach) provides additional structured access to procurement records. No authentication is required for public data access.

## Use Cases

- Analyzing bid competitiveness and identifying companies with unusually high win rates
- Detecting potential bid-rigging through price pattern analysis
- Mapping the supplier base of specific government agencies
- Due diligence on companies that derive significant revenue from public procurement
- Competitive intelligence through analysis of competitor bid submissions

## Integration

Prismatic Platform integrates public procurement data as a core component of the Czech business intelligence pipeline. Procurement records are cross-referenced with ARES company data, Registr smluv contracts, CEDR subsidies, and Hlidac statu analytics to provide comprehensive views of government-private sector relationships. The adapter tracks win rates, average bid-to-award ratios, and flags statistical anomalies in procurement patterns.

## Related Sources

- [Registr smluv](/osint/registr-smluv/) - Contracts resulting from procurement awards
- [UOHS](/osint/uohs/) - Competition authority reviewing procurement irregularities
- [Hlidac statu](/osint/hlidac-statu/) - Government watchdog with procurement analytics
- [ARES](/osint/ares/) - Czech business [registry](@/glossary/registry-otp.md) for bidder identification
- [CEDR](/osint/cedr/) - Central Register of Subsidies
