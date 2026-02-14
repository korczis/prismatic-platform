+++
title = "Prismatic Czech Courts"
weight = 38
[extra]
category = "OSINT"
files = 10
description = "Czech court decision and insolvency register data extraction"
status = "Active"
+++

## Overview

Prismatic Czech Courts is an [OSINT](@/glossary/osint.md) component of the Prismatic Platform's [umbrella](@/glossary/umbrella-application.md) architecture. It extracts and structures data from Czech judicial sources including court decisions, insolvency proceedings, and enforcement records for intelligence analysis and compliance screening. The application connects to public judicial data sources through configurable provider adapters with [rate limiting](@/glossary/rate-limiting.md), caching, and error recovery built in.

Czech courts publish a substantial volume of structured and semi-structured data through public portals. This application transforms that raw judicial data into normalized, searchable intelligence that feeds into the platform's broader [intelligence synthesis](@/capabilities/intelligence-synthesis.md) pipeline. Every extracted record carries full [provenance](@/glossary/provenance-mandatory.md) metadata, enabling traceability from any intelligence product back to its original judicial source.

## Court Decision Scraping

### Data Sources

| Source | URL | Data Type | Update Frequency |
|--------|-----|-----------|-----------------|
| **Justice.cz** | justice.cz | Commercial register filings | Daily |
| **ISIR** | isir.justice.cz | Insolvency proceedings | Real-time |
| **InfoSoud** | infosoud.justice.cz | Court hearings and decisions | Daily |
| **InfoJednani** | infojednani.justice.cz | Court session schedules | Daily |
| **eJustice** | ejustice.cz | Electronic court submissions | Per submission |

### Extraction Pipeline

```
Source Portal --> HTTP Client --> HTML Parser --> Entity Extractor --> Normalizer --> Storage
      |               |              |                |                  |            |
   Public URL     Rate-limited    Floki/HTML5     Regex + NLP       Schema       Ecto +
   + Params       + Cached        Parsing         Extraction        Mapping       ETS
```

Each source has a dedicated adapter implementing the OSINT provider [protocol](@/glossary/protocol.md), ensuring consistent behavior across all judicial data sources:

```elixir
# Extract court decision with full provenance
{:ok, decision} = PrismaticCzechCourts.extract_decision(%{
  court: "Mestsky soud v Praze",
  case_number: "25 Cm 42/2024",
  include_parties: true,
  include_related: true
})

# Result includes provenance metadata
%{
  case_number: "25 Cm 42/2024",
  court: "Mestsky soud v Praze",
  decision_date: ~D[2024-11-15],
  decision_type: :rozsudek,
  parties: [%{role: :plaintiff, name: "..."}, %{role: :defendant, name: "..."}],
  provenance: %{source: "infosoud.justice.cz", extracted_at: ~U[...], hash: "sha256:..."}
}
```

## NLP Extraction

Court documents contain unstructured text that requires natural language processing for entity and relationship extraction:

| NLP Task | Technique | Output | Accuracy |
|----------|-----------|--------|----------|
| **Party Identification** | Named entity recognition | Party names, roles, identification numbers | > 95% |
| **Date Extraction** | Temporal expression parsing | Decision dates, filing dates, deadlines | > 98% |
| **Amount Extraction** | Currency pattern matching | Claimed amounts, awarded damages, fees | > 97% |
| **Legal Reference** | Citation parsing | Referenced laws, prior decisions, regulations | > 92% |
| **Outcome Classification** | Text classification | Decision type (granted, dismissed, settled) | > 90% |

### Entity Types Extracted

| Entity | Identifier | Cross-Reference |
|--------|-----------|----------------|
| **Natural Persons** | Birth number (rodne cislo), name | Czech population register |
| **Legal Entities** | ICO (identification number) | ARES, Commercial register |
| **Court** | Court code | Court system registry |
| **Judge** | Name + court | InfoSoud judge registry |
| **Attorney** | CAK number | Czech Bar Association |
| **Case** | Case number (spisovka znacka) | Cross-court linkage |

## Insolvency Register Monitoring

The Czech Insolvency Register (ISIR) is a critical compliance data source. Prismatic Czech Courts provides continuous monitoring with configurable alert policies:

### ISIR Monitoring Architecture

```
ISIR API --> Polling Worker --> Change Detector --> Alert Engine --> Notification
    |             |                  |                  |               |
 REST API    Configurable        Diff against        Policy-based   PubSub +
 + RSS       interval (5min)    last known state    evaluation      webhook
```

| Monitoring Capability | Description | Alert Trigger |
|----------------------|-------------|---------------|
| **New Filing Detection** | Detect new insolvency petitions | ICO match against watchlist |
| **Status Change Tracking** | Track proceedings through stages | Any status transition |
| **Creditor Deadline Alerts** | Monitor claim filing deadlines | Days before deadline threshold |
| **Resolution Monitoring** | Track resolution method and outcomes | Resolution type change |
| **Cross-Entity Detection** | Link related proceedings by directors/owners | Shared entity identification |

### Insolvency Stages Tracked

| Stage | Czech Term | Significance |
|-------|-----------|-------------|
| **Filed** | Podani insolvencniho navrhu | Initial petition -- high priority alert |
| **Accepted** | Zahajeni insolvencniho rizeni | Formal proceedings begun |
| **Moratorium** | Moratorium | Temporary protection period |
| **Bankruptcy** | Prohlaseni konkursu | Full insolvency declared |
| **Reorganization** | Reorganizace | Court-supervised restructuring |
| **Debt Relief** | Oddluzeni | Personal debt relief plan |
| **Resolved** | Ukonceni rizeni | Proceedings concluded |

## Entity Resolution

Court records contain entity references in inconsistent formats. The [entity resolution](@/glossary/entity-resolution.md) engine links these to canonical entity records:

```elixir
# Resolve court party to canonical entity
{:ok, entity} = PrismaticCzechCourts.resolve_party(%{
  name: "FIRMA, s.r.o.",
  ico: "12345678",
  role: :defendant
})

# Links to unified entity profile across all Czech legal sources
%{
  canonical_id: "CZ-ICO-12345678",
  names: ["Firma s.r.o.", "FIRMA, s.r.o.", "Firma sro"],
  court_cases: 3,
  insolvency_status: :none,
  commercial_register: %{status: :active, registered: ~D[2015-03-12]},
  confidence: 0.98
}
```

## Legal Intelligence Products

The application produces structured intelligence products from raw judicial data:

| Product | Description | Consumer |
|---------|-------------|----------|
| **Entity Legal Profile** | Complete judicial history for an entity | Due diligence, KYC |
| **Insolvency Risk Assessment** | Predictive risk scoring based on court patterns | Credit risk, compliance |
| **Litigation Landscape** | Aggregate analysis of court activity by region/type | Market intelligence |
| **Director Cross-Reference** | Director involvement across multiple entities and cases | Beneficial ownership |
| **Compliance Screening** | Automated watchlist matching against court records | AML, sanctions |

## Architecture

| Component | Description |
|-----------|-------------|
| **[Supervision Tree](@/glossary/supervision-tree.md)** | [OTP](@/glossary/otp.md) [supervisor](@/glossary/supervisor.md) managing court crawlers, ISIR monitors, and entity linkers |
| **Public API** | Facade module exposing court data extraction and monitoring |
| **Configuration** | Runtime configuration via `config/runtime.exs` with per-source settings |
| **Tests** | Comprehensive test suite with [property-based testing](@/glossary/property-based-testing.md) and fixture-based integration tests |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** | Core [OSINT](@/glossary/osint.md) framework [protocols](@/glossary/protocol.md) and provider abstractions |
| **[Prismatic OSINT Czech Legal](@/apps/prismatic-osint-czech-legal.md)** | Czech legal registry integration for cross-source correlation |
| **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** | Persistent storage for court records and monitoring state |
| **[Prismatic Nabla](@/apps/prismatic-nabla.md)** | [Confidence scoring](@/glossary/confidence-scoring.md) for entity resolution and risk assessment |
| **[Prismatic](@/apps/prismatic.md)** | Investigation workflow integration for legal intelligence |

## Related Components

- [Prismatic OSINT Czech Legal](@/apps/prismatic-osint-czech-legal.md) - Czech legal registry adapters
- [Prismatic Czech Autocrawler](@/apps/prismatic-czech-autocrawler.md) - Automated Czech registry crawling
- [Prismatic Web](@/apps/prismatic-web.md) - [LiveView](@/glossary/liveview.md) dashboards
- [Prismatic API](@/apps/prismatic-api.md) - REST [API gateway](@/glossary/api-gateway.md)
- [Prismatic Storage](@/apps/prismatic-storage.md) - Data persistence layer

## Related Agents

- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages court intelligence for competitive due diligence and risk assessment
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Manages alerts from insolvency register monitoring and court filing detection
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures court-derived intelligence carries full judicial provenance metadata

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-source legal intelligence fusion across ARES, Justice.cz, and ISIR
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous insolvency register monitoring with configurable alert policies
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Provenance mandatory enforcement on all extracted court record data
