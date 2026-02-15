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

The module implements NLP extraction for unstructured court documents, identifying parties, dates, amounts, legal references, and outcome classifications with high accuracy. An [entity resolution](@/glossary/entity-resolution.md) engine links court party references to canonical entity records across all Czech legal sources. The ISIR (Insolvency Register) monitoring subsystem provides continuous monitoring with configurable alert policies for new filings, status changes, creditor deadlines, and cross-entity proceedings detection.

## Architecture

```
Source Portal --> HTTP Client --> HTML Parser --> Entity Extractor --> Normalizer --> Storage
      |               |              |                |                  |            |
   Public URL     Rate-limited    Floki/HTML5     Regex + NLP       Schema       Ecto +
   + Params       + Cached        Parsing         Extraction        Mapping       ETS
```

The ISIR monitoring architecture uses a polling worker with change detection:

```
ISIR API --> Polling Worker --> Change Detector --> Alert Engine --> Notification
    |             |                  |                  |               |
 REST API    Configurable        Diff against        Policy-based   PubSub +
 + RSS       interval (5min)    last known state    evaluation      webhook
```

Each source has a dedicated adapter implementing the OSINT provider [protocol](@/glossary/protocol.md), ensuring consistent behavior across all judicial data sources. The [OTP](@/glossary/otp.md) [supervision tree](@/glossary/supervision-tree.md) manages court crawlers, ISIR monitors, and entity linkers as independent supervised processes.

## Key Modules

| Module | Responsibility |
|--------|----------------|
| `PrismaticCzechCourts` | Public facade: `extract_decision/1`, `resolve_party/1`, `monitor_isir/1` |
| `PrismaticCzechCourts.Application` | OTP application entry point |

| Data Source | URL | Data Type | Update Frequency |
|-------------|-----|-----------|-----------------|
| Justice.cz | justice.cz | Commercial register filings | Daily |
| ISIR | isir.justice.cz | Insolvency proceedings | Real-time |
| InfoSoud | infosoud.justice.cz | Court hearings and decisions | Daily |
| InfoJednani | infojednani.justice.cz | Court session schedules | Daily |
| eJustice | ejustice.cz | Electronic court submissions | Per submission |

NLP extraction capabilities:

| NLP Task | Technique | Accuracy |
|----------|-----------|----------|
| Party Identification | Named entity recognition | > 95% |
| Date Extraction | Temporal expression parsing | > 98% |
| Amount Extraction | Currency pattern matching | > 97% |
| Legal Reference | Citation parsing | > 92% |
| Outcome Classification | Text classification | > 90% |

## Configuration

```elixir
config :prismatic_czech_courts,
  sources: [:justice_cz, :isir, :infosoud, :infojednani, :ejustice],
  isir_polling_interval: :timer.minutes(5),
  rate_limit_per_source: {1, :second},
  entity_resolution_enabled: true,
  nlp_extraction_enabled: true,
  watchlist_matching: true
```

## API Reference

```elixir
# Extract court decision with full provenance
{:ok, decision} = PrismaticCzechCourts.extract_decision(%{
  court: "Mestsky soud v Praze",
  case_number: "25 Cm 42/2024",
  include_parties: true,
  include_related: true
})

# Resolve court party to canonical entity
{:ok, entity} = PrismaticCzechCourts.resolve_party(%{
  name: "FIRMA, s.r.o.",
  ico: "12345678",
  role: :defendant
})
# => %{canonical_id: "CZ-ICO-12345678", confidence: 0.98}

# Set up ISIR monitoring for entity
{:ok, monitor} = PrismaticCzechCourts.monitor_isir(ico: "12345678",
  alerts: [:new_filing, :status_change, :creditor_deadline])
```

## Testing

Source adapter tests use HTML fixtures captured from actual Czech court portals. NLP extraction tests verify party identification, date extraction, and amount parsing against annotated court document samples. Entity resolution tests verify cross-registry linking using known entity relationships.

Integration tests exercise the full pipeline from source portal through extraction, NLP processing, entity resolution, and storage. ISIR monitoring tests verify change detection and alert generation using simulated insolvency proceeding state transitions.

## Integration Points

| Application | Relationship |
|-------------|--------------|
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | Core OSINT framework protocols and provider abstractions |
| [Prismatic OSINT Czech Legal](/apps/prismatic-osint-czech-legal/) | Czech legal registry integration for cross-source correlation |
| [Prismatic Storage Core](/apps/prismatic-storage-core/) | Persistent storage for court records and monitoring state |
| [Prismatic Nabla](/apps/prismatic-nabla/) | [Confidence scoring](@/glossary/confidence-scoring.md) for entity resolution and risk assessment |
| [Prismatic](/apps/prismatic/) | Investigation workflow integration for legal intelligence |

## NABLA Compliance

| NABLA Axiom | Czech Courts Enforcement | Implementation |
|-------------|------------------------|----------------|
| Provenance Mandatory | Every extracted record carries source URL, timestamp, and hash | Full judicial source provenance on all intelligence products |
| Signal Plurality | Cross-source correlation across multiple court portals | ISIR, InfoSoud, Justice.cz provide independent signals |
| Time Decay | Insolvency stage tracking with temporal metadata | Proceeding status timestamps enable temporal analysis |
| Contradiction Preservation | Conflicting court data across sources preserved | Cross-registry discrepancies flagged for review |
| Unknown Valid | Low-confidence entity resolutions explicitly marked | Confidence scores on all entity resolution results |

## Performance

| Operation | Latency | Notes |
|-----------|---------|-------|
| Decision extraction | 1-5s | Depends on source portal response |
| Entity resolution | < 100ms | Against cached canonical records |
| ISIR change detection | < 500ms | Diff against stored state |
| NLP extraction | 200ms-2s | Depends on document length |

[Telemetry](@/glossary/telemetry.md) events: `[:prismatic, :czech_courts, :extraction]`, `[:prismatic, :czech_courts, :isir_alert]`.

## Related Resources

- [Prismatic OSINT Czech Legal](/apps/prismatic-osint-czech-legal/) -- Czech legal registry adapters
- [Prismatic Czech Autocrawler](/apps/prismatic-czech-autocrawler/) -- Automated Czech registry crawling
- [Prismatic DD](/apps/prismatic-dd/) -- Due diligence workflows
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Court intelligence for competitive due diligence
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Insolvency register monitoring alerts
- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Judicial provenance metadata enforcement
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Cross-source legal intelligence fusion
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Continuous insolvency register monitoring
- [NABLA Axioms](@/capabilities/nabla-axioms.md) -- Provenance mandatory enforcement on court records
