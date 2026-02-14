+++
title = "Prismatic OSINT Business"
weight = 32
[extra]
icon = "building-office"
color = "emerald"
description = "Business and financial OSINT adapters - company data, sanctions, and financial intelligence"
category = "OSINT"
files = "310"
status = "Production"
+++

## Overview

Prismatic [OSINT](@/glossary/osint.md) Business provides [adapter pattern](@/glossary/adapter-pattern.md) implementations for business and financial intelligence sources, integrating with corporate registries, [sanctions screening](@/glossary/sanctions-screening.md) databases, financial disclosure systems, and business intelligence platforms to build comprehensive entity profiles for due diligence and risk assessment. Each adapter normalizes source-specific data formats into the platform's unified [entity resolution](@/glossary/entity-resolution.md) schema, enabling cross-source correlation through the [knowledge graph](@/glossary/knowledge-graph.md).

The application implements multi-registry company verification, cross-referencing entity identifiers (ICO, DUNS, LEI, registration numbers) across Czech, European, and global corporate registries to build verified entity profiles with [confidence scoring](@/glossary/confidence-scoring.md) derived from the platform's [NABLA epistemic framework](@/glossary/nabla-infinity.md). When multiple registries provide conflicting data about an entity's status, ownership, or address, the system preserves both signals following the [contradiction preservation](@/glossary/contradiction-preservation.md) axiom rather than arbitrarily choosing one source over another.

Sanctions screening integrates OFAC, EU consolidated, and UN sanctions lists through a unified screening API that supports fuzzy name matching, alias resolution, and date-of-birth verification for natural persons. Corporate structure mapping traces parent-subsidiary relationships across jurisdictions, enabling risk propagation analysis where a sanctioned parent entity's risk status cascades to its subsidiaries with distance-weighted [risk score](@/glossary/risk-score.md) attenuation.

## Architecture

```
Query Router ──> Source Adapter ──> Response Parser ──> Entity Normalizer ──> Profile Store
      │               │                   │                    │                    │
  Multi-Registry   ARES/Justice       JSON/XML/HTML        Unified Schema      PostgreSQL
  Parallel Query   Open Corporates    Normalization        Cross-Reference     Knowledge Graph
  Cost Optimizer   OFAC/EU/UN         Validation           Confidence Score    Meilisearch
      │               │                   │                    │                    │
      └───────────────┴───────────────────┴────────────────────┴────────────────────┘
                                       │
                                Sanctions Screener ──> Fuzzy Name Matcher
                                       │
                                Structure Mapper ──> Ownership Graph
```

All parsing and entity normalization follows [pure function](@/glossary/pure-function.md) principles. Network requests execute in isolated processes under the [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) with [rate limiting](@/glossary/rate-limiting.md) and [circuit breaker](@/glossary/circuit-breaker.md) patterns per source. Source credential management handles API key rotation and [OAuth2](@/glossary/oauth2.md) token refresh automatically.

## Key Features

### Company Intelligence
- Multi-registry company search and verification across Czech (ARES, Justice.cz), European (Open Corporates), and global sources
- Officer and director identification with cross-registry verification and historical appointment tracking
- Corporate structure mapping tracing parent/subsidiary relationships across jurisdictions with ownership percentage tracking
- Filing and disclosure tracking including annual accounts, ownership changes, and regulatory submissions

### Financial Intelligence
- Sanctions screening across OFAC, EU, and UN lists with fuzzy name resolution and alias matching
- PEP (Politically Exposed Person) identification through regulatory and public source cross-referencing
- Adverse media monitoring for negative news, regulatory actions, and enforcement proceedings
- Financial statement analysis with key ratio extraction and temporal trend detection

### Czech Business Sources
- ARES integration (business registry) with full entity profile extraction and real-time availability
- Justice.cz (commercial register) access for corporate filings, board composition, and insolvency status
- RZP (trade license register) for professional qualification and activity verification
- CEDR (subsidy tracking) for government grant and support payment monitoring

### Cross-Registry Verification
- Entity identity verification through multi-source cross-referencing with weighted confidence scores
- Automated detection of inconsistencies between registry sources with [audit trail](@/glossary/audit-trail.md) documentation
- [Entity resolution](@/glossary/entity-resolution.md) algorithms handling name variations, transliterations, and legal form differences
- [Telemetry](@/glossary/telemetry.md) emission for verification latency, match rates, and source utilization [metrics](@/glossary/metrics.md)

## Integrated Sources

| Source | Data Type | Key Capability |
|--------|-----------|----------------|
| Open Corporates | Company | Global corporate data |
| Crunchbase | Business | Startup and funding data |
| OFAC | Sanctions | US sanctions screening |
| EU Sanctions | Sanctions | EU restrictive measures |
| ARES | Company | Czech business registry |
| CEDR | Financial | Czech subsidy tracking |

## Usage

```elixir
# Full company profile from multiple registries
{:ok, profile} = PrismaticOsintBusiness.company_profile(ico: "12345678")
# => %{name: "Example s.r.o.", registries: [:ares, :justice], confidence: 0.96}

# Sanctions screening with fuzzy matching
{:ok, result} = PrismaticOsintBusiness.sanctions_check("Entity Name",
  lists: [:ofac, :eu, :un], threshold: 0.85)
# => %{matches: [...], clear: true, screening_id: "scr_..."}

# Cross-registry entity verification
{:ok, verified} = PrismaticOsintBusiness.verify_entity(
  name: "Example s.r.o.",
  ico: "12345678",
  sources: [:ares, :justice, :open_corporates]
)
# => %{verified: true, consistency: 0.94, discrepancies: []}

# Corporate structure discovery
{:ok, structure} = PrismaticOsintBusiness.corporate_structure(ico: "12345678")
```

## Integration Points

- **[Prismatic OSINT Sources](@/apps/prismatic-osint-sources.md)** -- Business adapters registered in the unified OSINT source catalog
- **[Prismatic OSINT EU Institutions](@/apps/prismatic-osint-eu-institutions.md)** -- EU sanctions and financial data complementing business intelligence
- **[Prismatic Czech Autocrawler](@/apps/prismatic-czech-autocrawler.md)** -- Czech registry data feeding business entity profiles
- **[Prismatic Graph](@/apps/prismatic-graph.md)** -- Entity relationship mapping in the [knowledge graph](@/glossary/knowledge-graph.md)

## Related Components

- [Prismatic DD](@/apps/prismatic-dd.md) -- Due diligence workflows consuming business intelligence profiles
- [Prismatic Compliance](@/apps/prismatic-compliance.md) -- [Compliance framework](@/glossary/compliance-framework.md) assessment using sanctions screening data
- [Prismatic OSINT Core](@/apps/prismatic-osint-core.md) -- Core OSINT infrastructure shared across all source adapters

## Related Agents

- [Business Financial Intelligence Specialist](@/agents/business-financial-intelligence-specialist.md) -- Coordinates business intelligence analysis workflows
- [Czech Business Intelligence Specialist](@/agents/czech-business-intelligence-specialist.md) -- Specialized Czech business data analysis and verification
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Competitive intelligence leveraging business source data

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Multi-source business evidence fusion for entity profiling
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Contradiction preservation and confidence scoring for business data
- [Quality Gates](@/capabilities/quality-gates.md) -- Data quality validation enforcement on business intelligence
