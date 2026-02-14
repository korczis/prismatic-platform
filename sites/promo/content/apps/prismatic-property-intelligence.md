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

Prismatic Property Intelligence provides real estate analysis capabilities focused on the Czech market. It integrates with CUZK (Czech Office for Surveying, Mapping and Cadastre) land registry data, property databases, and market sources to enable property-based investigations, asset mapping, and real estate due diligence. In the context of [OSINT](@/glossary/osint.md) investigations, property records are among the most reliable public data sources because real estate transactions require legal registration that cannot be easily obscured. The Czech land registry (Katastr nemovitosti) provides a uniquely complete public dataset that Property Intelligence transforms into actionable intelligence through systematic extraction, correlation, and analysis.

The module reconstructs ownership chains by traversing historical land registry entries, identifying when properties changed hands, through which legal entities, and at what declared valuations. This is particularly valuable for corporate due diligence where shell company structures may be used to obscure beneficial ownership of valuable real estate assets. By correlating property ownership data with corporate registry information from [Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md), the module can reveal connections between seemingly unrelated entities -- a capability central to the platform's [entity resolution](@/glossary/entity-resolution.md) pipeline. The [NABLA](@/glossary/nabla-infinity.md) framework's [signal plurality](@/glossary/signal-plurality.md) axiom is enforced throughout: property ownership claims require corroboration from multiple registry sources before being established as facts.

Property Intelligence also monitors the real estate market for anomalies -- properties sold significantly below market value, rapid ownership transfers suggesting money laundering patterns, or concentrated property acquisition by entities with opaque ownership structures. These anomalies are surfaced with [confidence scoring](@/glossary/confidence-scoring.md) that reflects the strength of the underlying evidence.

## Architecture

```
CUZK ISKN → Registry Pipeline → Normalization → Graph Construction → Analysis
Market DB → Market Pipeline  →       ↓                  ↓               ↓
Corp Reg  → Entity Pipeline  → Unified Schema    KuzuDB Storage    Anomaly Detection
                                     ↓                  ↓               ↓
                              Deduplication      Ownership Chains   Alert Generation
                              Geocoding          Valuation Model    Report Output
```

The module is structured around three [data pipeline](@/glossary/data-pipeline.md)s. The **Registry Pipeline** connects to CUZK's ISKN system to fetch parcel data, ownership records, and encumbrance information. The **Market Pipeline** aggregates listings, transaction prices, and valuation estimates from commercial real estate databases. The **Analysis Pipeline** combines both data sources with corporate registry data to produce enriched property intelligence graphs stored in [KuzuDB](@/glossary/kuzudb.md) for relationship traversal.

Each pipeline runs as a supervised [GenServer](@/glossary/genserver.md) with configurable polling intervals and [rate limiting](@/glossary/rate-limiting.md) to respect data source constraints. The [Elixir](@/glossary/elixir.md) [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) ensures that pipeline failures are isolated and automatically recovered without affecting other active analyses.

## Key Features

### Property Analysis
- Ownership chain reconstruction across historical land registry entries
- Property valuation estimation using comparable sales and location-based models
- Encumbrance and lien tracking including mortgages, easements, and court orders
- Transaction history analysis with price anomaly detection using [Monte Carlo verification](@/glossary/monte-carlo-verification.md)

### Asset Mapping
- Corporate real estate portfolio mapping from ICO (company ID) to all owned parcels
- Beneficial ownership [inference](@/glossary/inference.md) through property chains and corporate structures
- Shell company property detection using ownership pattern heuristics in the [knowledge graph](@/glossary/knowledge-graph.md)
- Cross-border property intelligence for entities with Czech and foreign holdings

### Market Intelligence
- Regional market trend analysis with price-per-square-meter tracking
- Comparable property identification for valuation support
- Development activity monitoring through building permit data
- Zoning and planning data integration from municipal sources

### Due Diligence Reporting
- Automated due diligence report generation with [audit trail](@/glossary/audit-trail.md) for every finding
- [GDPR](@/glossary/gdpr.md)-compliant data handling for personal property ownership records
- [Compliance framework](@/glossary/compliance-framework.md) alignment with Czech AML regulations
- Evidence packaging for regulatory submission through [Prismatic CER](@/apps/prismatic-cer.md)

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

- **[Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md)** -- Corporate registry data for ownership correlation and [entity resolution](@/glossary/entity-resolution.md)
- **[Prismatic Narrative](@/apps/prismatic-narrative.md)** -- Timeline generation from property transaction histories for investigation reports
- **[Prismatic CER](@/apps/prismatic-cer.md)** -- Compliance evidence storage and regulatory submission for due diligence reports
- **[Prismatic Deduction](@/apps/prismatic-deduction.md)** -- Rule-based [inference](@/glossary/inference.md) over property ownership patterns for shell company detection

## Related Components

- [Prismatic Czech Registry](@/apps/prismatic-czech-autocrawler.md) -- Corporate registry data for ownership correlation
- [Prismatic Narrative](@/apps/prismatic-narrative.md) -- Timeline generation from property transaction histories
- [Prismatic CER](@/apps/prismatic-cer.md) -- Compliance evidence storage for due diligence reports
- [Prismatic Deduction](@/apps/prismatic-deduction.md) -- Rule-based inference over property ownership patterns

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures property intelligence claims meet evidentiary standards
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Connects property insights with corporate and financial intelligence domains
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews data pipeline architecture for scalability and resilience

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source property data fusion for comprehensive ownership analysis
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Property ownership claims validated through structural, logical, and formal verification
- [Nabla Axioms](@/capabilities/nabla-axioms.md) -- Signal plurality enforcement on property intelligence assertions
