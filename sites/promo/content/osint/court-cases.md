+++
title = "Court Cases (Czech)"
weight = 65
[extra]
category = "czech"
type = "legal"
module = "CourtCases"
description = "Czech court decision database covering civil, criminal, administrative, and constitutional rulings"
has_api = false
url = "https://rozhodnuti.justice.cz"
rate_limit = "Public web access, no official rate limit"
capabilities = ["Decision Search", "Case Law Lookup", "Judge Identification", "Legal Reasoning Analysis", "Penalty Records", "Appeal Tracking"]
+++

## Overview

The Czech Court Decisions database (rozhodnuti.justice.cz) is the official public repository of court decisions maintained by the Czech Ministry of Justice. It provides access to decisions from the Supreme Court (Nejvyssi soud), Supreme Administrative Court (Nejvyssi spravni soud), Constitutional Court (Ustavni soud), and selected lower court decisions. The database is searchable by case number, subject matter, judge, date, and full-text content.

For [OSINT](@/glossary/osint.md) purposes, Czech court decisions reveal critical intelligence about entities and individuals: criminal convictions, civil disputes, administrative sanctions, insolvency proceedings, and intellectual property disputes. This data is essential for comprehensive due diligence, litigation risk assessment, and compliance verification. Decisions often name parties, their representatives, and contain detailed factual findings.

Within Prismatic, the Court Cases module provides legal intelligence that complements corporate data from [ARES](@/osint/ares.md), competition decisions from [UOHS](@/osint/uohs.md), and insolvency data from the [Insolvency Registry](@/osint/insolvencni-rejstrik.md).

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Supreme Court Decisions** | Civil and criminal cassation rulings |
| **Supreme Administrative Court** | Administrative law and tax disputes |
| **Constitutional Court** | Constitutional complaints and abstract review |
| **High Court Decisions** | Selected appellate decisions |
| **Regional Court Decisions** | Selected first-instance and appellate decisions |
| **Case Metadata** | Case numbers, dates, judges, parties |
| **Legal Reasoning** | Full-text decision rationale |

### Decision Record Fields

| Field | Description |
|-------|-------------|
| **Case Number** | Court identifier (e.g., 29 Cdo 1234/2024) |
| **Court** | Issuing court name and division |
| **Date** | Decision date |
| **Judge/Senate** | Deciding judge or senate composition |
| **Subject Area** | Legal domain (civil, criminal, admin) |
| **Decision Type** | Judgment, resolution, ruling |
| **Parties** | Named parties (may be anonymized) |
| **Outcome** | Granted, dismissed, reversed, etc. |
| **Full Text** | Complete decision text with reasoning |

## Use Cases

### Legal Due Diligence
- Search for litigation history of target entities
- Identify criminal proceedings involving company officers
- Assess pattern of commercial disputes
- Cross-reference with [Justice.cz](@/osint/justice-cz.md) for corporate details of parties

### Compliance and Risk Assessment
- Check for criminal convictions of company directors
- Identify entities involved in fraud or corruption cases
- Monitor administrative sanctions and appeals
- Assess regulatory compliance track record

### Litigation Intelligence
- Track judicial interpretation trends
- Monitor case law developments in specific legal areas
- Identify successful legal strategies and arguments
- Map judge assignment patterns in specialized courts

## Integration

```elixir
# Search court decisions by entity name
{:ok, decisions} = CourtCases.search(entity: "Example s.r.o.")
# => [
#   %{
#     case_number: "29 Cdo 1234/2024",
#     court: "Nejvyssi soud",
#     date: ~D[2024-06-15],
#     subject: :commercial,
#     outcome: :dismissed,
#     parties: ["Example s.r.o.", "Supplier a.s."],
#     judge: "JUDr. Jan Novak"
#   }
# ]

# Search by case number
{:ok, decision} = CourtCases.by_case_number("29 Cdo 1234/2024")

# Search criminal decisions for a person
{:ok, criminal} = CourtCases.search(person: "Jan Novak", area: :criminal)

# Full-text search in decision reasoning
{:ok, results} = CourtCases.fulltext_search("podvod AND jednatel")

# Get decisions by court and date range
{:ok, recent} = CourtCases.by_court("Nejvyssi spravni soud",
  from: ~D[2025-01-01], to: ~D[2025-06-30])

# Track appeal chain for a case
{:ok, chain} = CourtCases.appeal_chain("29 Cdo 1234/2024")
```

### Legal Risk Assessment Pipeline

```elixir
defmodule PrismaticPerimeter.Risk.LegalRiskAssessment do
  @moduledoc """
  Assesses legal risk for entities by analyzing court decision history
  combined with corporate and competition data.
  """

  def assess_legal_risk(ico) do
    with {:ok, company} <- Ares.get_full_details(ico),
         {:ok, court_decisions} <- CourtCases.search(entity: ico),
         {:ok, insolvency} <- InsolvencniRejstrik.search(ico),
         {:ok, competition} <- Uohs.search_decisions(entity: ico) do
      {:ok, %{
        entity: company,
        court_history: court_decisions,
        insolvency_status: insolvency,
        competition_decisions: competition,
        risk_score: calculate_legal_risk(court_decisions, insolvency, competition),
        criminal_flags: filter_criminal(court_decisions),
        active_litigation: filter_active(court_decisions)
      }}
    end
  end
end
```

## Access Details

| Aspect | Details |
|--------|---------|
| **Authentication** | None required |
| **API** | Web scraping only (no structured API) |
| **Rate Limit** | No official limit, respectful crawling expected |
| **Data Format** | HTML (web interface) |
| **Cost** | Free public access |
| **Coverage** | Supreme Court, SAC, Constitutional Court, selected lower courts |
| **Language** | Czech only |

## Related Sources

- [Justice.cz](@/osint/justice-cz.md) - Commercial register and corporate details
- [Insolvency Registry](@/osint/insolvencni-rejstrik.md) - Insolvency proceedings
- [UOHS](@/osint/uohs.md) - Competition law decisions
- [Executors](@/osint/executors.md) - Execution proceedings
- [ARES](@/osint/ares.md) - Entity identification for case parties
