+++
title = "Prismatic Property Intelligence"
weight = 55
[extra]
icon = "home-modern"
color = "teal"
description = "Real estate intelligence from Czech land registry and property databases"
category = "Intelligence"
files = "130"
status = "Development"
+++

## Overview

Prismatic Property Intelligence provides real estate analysis capabilities focused on the Czech market. It integrates with CUZK (Czech Office for Surveying, Mapping and Cadastre) land [registry](@/glossary/registry-otp.md) data, property databases, and market sources to enable property-based investigations, asset mapping, and real estate due diligence. In the context of [OSINT](@/glossary/osint.md) investigations, property records are among the most reliable public data sources because real estate transactions require legal registration that cannot be easily obscured.

The module reconstructs ownership chains by traversing historical land registry entries, identifying when properties changed hands, through which legal entities, and at what declared valuations. This is particularly valuable for corporate due diligence where shell company structures may be used to obscure beneficial ownership of valuable real estate assets. By correlating property ownership data with corporate registry information from [Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md), the module can reveal connections between seemingly unrelated entities.

Property Intelligence also monitors the real estate market for anomalies -- properties sold significantly below market value, rapid ownership transfers suggesting money laundering patterns, or concentrated property acquisition by entities with opaque ownership structures.

## Architecture

The module is structured around three [data pipeline](@/glossary/data-pipeline.md)s. The **Registry Pipeline** connects to CUZK's ISKN system to fetch parcel data, ownership records, and encumbrance information. The **Market Pipeline** aggregates listings, transaction prices, and valuation estimates from commercial real estate databases. The **Analysis Pipeline** combines both data sources with corporate registry data to produce enriched property intelligence graphs stored in [KuzuDB](@/glossary/kuzudb.md) for relationship traversal.

Each pipeline runs as a supervised [GenServer](@/glossary/genserver.md) with configurable polling intervals and [rate limiting](@/glossary/rate-limiting.md) to respect data source constraints.

## Key Features

### Property Analysis
- Ownership chain reconstruction across historical land registry entries
- Property valuation estimation using comparable sales and location-based models
- Encumbrance and lien tracking including mortgages, easements, and court orders
- Transaction history analysis with price anomaly detection

### Asset Mapping
- Corporate real estate portfolio mapping from ICO (company ID) to all owned parcels
- Beneficial ownership [inference](@/glossary/inference.md) through property chains and corporate structures
- Shell company property detection using ownership pattern heuristics
- Cross-border property intelligence for entities with Czech and foreign holdings

### Market Intelligence
- Regional market trend analysis with price-per-square-meter tracking
- Comparable property identification for valuation support
- Development activity monitoring through building permit data
- Zoning and planning data integration from municipal sources

## Usage

```elixir
# Map all properties owned by a company (by ICO)
{:ok, portfolio} = PrismaticPropertyIntelligence.portfolio(ico: "12345678")
# => %{parcels: [...], total_area_m2: 45_230, estimated_value_czk: 128_500_000}

# Reconstruct ownership chain for a specific parcel
{:ok, chain} = PrismaticPropertyIntelligence.ownership_chain(
  parcel_id: "KU:732234/LV:1542",
  depth: :full)

# Property valuation estimate based on comparables
{:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(
  property_id: property_id,
  method: :comparable_sales,
  radius_km: 5)

# Detect anomalous transactions in a region
{:ok, anomalies} = PrismaticPropertyIntelligence.detect_anomalies(
  region: :praha,
  period: {~D[2025-01-01], ~D[2025-12-31]},
  threshold: 0.3)
```

## Integration Points

Property Intelligence feeds directly into [Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md) for corporate ownership correlation. Investigation results can be rendered as timelines through [Prismatic Narrative](@/apps/prismatic-narrative.md) and stored as compliance evidence in [Prismatic CER](@/apps/prismatic-cer.md). Entity relationships discovered through property chains are persisted in the platform's [KuzuDB](@/glossary/kuzudb.md) graph database for cross-domain traversal.

## Related Components

- [Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md) -- Corporate registry data for ownership correlation
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Timeline generation from property transaction histories
- [Prismatic CER](@/apps/prismatic-cer.md) -- Compliance evidence storage for due diligence reports
- [Prismatic Deduction](@/apps/prismatic-deduction.md) -- Rule-based inference over property ownership patterns
