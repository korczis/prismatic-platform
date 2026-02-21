+++
title = "Sanctions Screening"
weight = 29
[extra]
description = "Automated checking against EU, US, UK, and UN sanctions lists"
category = "osint"
related_terms = ["osint", "intelligence-fusion", "nis2", "easm", "entity-resolution", "security-rating"]
+++

## Definition

Sanctions screening is the regulatory compliance process of systematically checking individuals, organizations, vessels, addresses, and other entities against official sanctions lists maintained by governmental and supranational authorities. The primary lists include the European Union Consolidated Sanctions List, the United States Office of Foreign Assets Control (OFAC) Specially Designated Nationals (SDN) list, the United Kingdom Office of Financial Sanctions Implementation (OFSI) list, and the United Nations Security Council Consolidated List. The process identifies sanctioned entities, Politically Exposed Persons (PEPs), and entities subject to restrictive measures including asset freezes, travel bans, arms embargoes, and trade restrictions.

Sanctions screening operates at the intersection of regulatory compliance, financial crime prevention, and national security. Organizations subject to sanctions regulations -- including financial institutions, insurance companies, trade facilitators, and increasingly technology companies -- must screen counterparties, customers, beneficial owners, and transactions against applicable lists before engaging in business relationships or processing payments. Failure to comply carries severe penalties including criminal prosecution, substantial fines (reaching billions of dollars for major violations), and reputational damage.

## Overview

The sanctions landscape has grown dramatically in complexity since the early 2000s. What began as relatively short lists maintained by a handful of authorities has expanded into a complex web of overlapping, sometimes contradictory, sanctions regimes maintained by dozens of jurisdictions. The EU alone maintains over 40 distinct sanctions programs targeting specific countries, entities, and activities. OFAC administers more than 30 sanctions programs. Each regime has its own legal basis, scope, exemptions, and reporting requirements.

Modern sanctions screening must address several technical challenges. Name matching is the most fundamental: sanctioned entities use aliases, transliterations across scripts (Arabic, Cyrillic, Chinese characters), and deliberate obfuscation. A single entity may appear under dozens of name variations across different lists. Effective screening requires fuzzy matching algorithms that account for phonetic similarity, character transposition, abbreviation, and cultural naming conventions (patronymics, honorifics, compound surnames).

Entity resolution compounds the name matching challenge. The same entity may appear on multiple lists with different identifying information. A Russian oligarch might appear on the EU list with a Cyrillic name transliteration, on the OFAC SDN list with a different romanization, and on the UN list with yet another spelling. Linking these records to a single entity requires cross-referencing dates of birth, nationalities, passport numbers, and other identifying attributes -- many of which may be incomplete or conflicting across sources.

The temporal dimension adds further complexity. Sanctions lists are updated frequently (OFAC updates multiple times per week), and screening must account for both current and historical sanctions status. An entity that was sanctioned, then delisted, and subsequently re-sanctioned presents different compliance implications than one that has never been sanctioned.

## Technical Details

### Matching Algorithms

Sanctions screening systems employ multiple matching strategies in combination to maximize detection while controlling false positive rates:

| Algorithm | Approach | Strength | Weakness |
|-----------|----------|----------|----------|
| **Exact Match** | Character-by-character comparison | Zero false positives | Misses any variation |
| **Soundex/Metaphone** | Phonetic encoding comparison | Catches pronunciation variants | Language-specific, high false positives |
| **Levenshtein Distance** | Edit distance between strings | Catches typos and minor variations | Computationally expensive at scale |
| **Jaro-Winkler** | Weighted character transposition similarity | Good for name matching | Sensitive to string length differences |
| **N-gram** | Substring overlap measurement | Language-independent | High false positive rate |
| **Token-based** | Word-level comparison with reordering | Handles name order variations | Misses partial name matches |
| **Machine Learning** | Trained classifier on labeled pairs | Adapts to domain patterns | Requires labeled training data |

Production screening systems typically combine multiple algorithms in a scoring pipeline, where each algorithm contributes a weighted score to a composite match confidence. Matches exceeding a configurable threshold are flagged for human review, while clear non-matches are passed automatically.

### List Management

Sanctions lists are published in various formats (XML, CSV, PDF, JSON) with different update frequencies and schemas. A robust screening system must normalize these heterogeneous sources into a unified internal format:

| List | Authority | Update Frequency | Format | Entries (approx.) |
|------|-----------|-----------------|--------|------------------|
| **EU Consolidated** | European Commission | Daily | XML (SCSB format) | 10,000+ |
| **OFAC SDN** | US Treasury | Multiple per week | XML, CSV, PDF | 12,000+ |
| **OFSI** | UK Treasury | Weekly | CSV, XML | 4,000+ |
| **UN Consolidated** | UN Security Council | As needed | XML | 800+ |
| **PEP Lists** | Various providers | Monthly | Proprietary | 1,000,000+ |

## Implementation in Prismatic Platform

The Prismatic Platform implements sanctions screening as part of its intelligence fusion pipeline, leveraging Elixir's concurrency model for parallel multi-list checking:

```elixir
defmodule PrismaticIntel.SanctionsScreening do
  @moduledoc """
  Multi-list sanctions screening with fuzzy matching and entity resolution.
  Checks entities against EU, OFAC, OFSI, and UN sanctions lists in parallel.
  """

  alias PrismaticIntel.SanctionsScreening.{
    ListManager,
    FuzzyMatcher,
    EntityResolver,
    ResultAggregator
  }

  @type screening_result :: %{
    entity: String.t(),
    matches: list(match()),
    risk_level: :clear | :potential_match | :confirmed_match,
    confidence: float(),
    lists_checked: list(atom()),
    checked_at: DateTime.t()
  }

  @type match :: %{
    list: atom(),
    entry_id: String.t(),
    matched_name: String.t(),
    similarity_score: float(),
    match_algorithm: atom(),
    sanctions_programs: list(String.t()),
    entry_type: :individual | :entity | :vessel | :aircraft
  }

  @lists [:eu_consolidated, :ofac_sdn, :ofsi, :un_consolidated]

  @spec screen_entity(String.t(), keyword()) :: {:ok, screening_result()} | {:error, term()}
  def screen_entity(entity_name, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.85)
    lists = Keyword.get(opts, :lists, @lists)

    tasks =
      Enum.map(lists, fn list ->
        Task.async(fn ->
          entries = ListManager.get_entries(list)
          FuzzyMatcher.find_matches(entity_name, entries, threshold)
        end)
      end)

    raw_matches =
      tasks
      |> Task.await_many(30_000)
      |> List.flatten()

    resolved_matches = EntityResolver.deduplicate(raw_matches)

    result = %{
      entity: entity_name,
      matches: resolved_matches,
      risk_level: classify_risk(resolved_matches),
      confidence: calculate_confidence(resolved_matches),
      lists_checked: lists,
      checked_at: DateTime.utc_now()
    }

    {:ok, result}
  end

  defp classify_risk([]), do: :clear
  defp classify_risk(matches) do
    max_score = matches |> Enum.map(& &1.similarity_score) |> Enum.max()
    cond do
      max_score >= 0.95 -> :confirmed_match
      max_score >= 0.85 -> :potential_match
      true -> :clear
    end
  end

  defp calculate_confidence(matches) do
    case matches do
      [] -> 1.0
      _ ->
        matches
        |> Enum.map(& &1.similarity_score)
        |> Enum.max()
    end
  end
end
```

The platform's screening results feed directly into security ratings and compliance assessments, particularly for NIS2 supply chain security requirements and ZKB regulatory compliance.

## Comparison with Alternatives

| Approach | Coverage | Speed | Accuracy | Cost |
|----------|----------|-------|----------|------|
| **In-house screening** | Customizable | Fast (local) | Depends on implementation | Development + maintenance |
| **Commercial SaaS** (Dow Jones, Refinitiv) | Comprehensive + PEP | API latency | High (tuned models) | Per-query pricing |
| **Bureau van Dijk/Moody's** | Financial focus | Moderate | Very high | Enterprise licensing |
| **Open-source lists only** | Government lists only | Fast | Limited (no PEP) | Free (lists) + development |
| **Prismatic integrated** | Multi-list + OSINT enrichment | Parallel, fast | High (fuzzy + resolution) | Platform integrated |

Commercial screening providers offer broader data coverage (particularly PEP databases, adverse media, and corporate ownership structures) but introduce API dependencies, per-query costs, and data residency concerns. In-house screening provides full control and eliminates per-query costs but requires significant investment in list management, matching algorithm development, and ongoing maintenance.

## Best Practices

Effective sanctions screening requires balancing detection sensitivity against false positive rates. Setting match thresholds too low generates overwhelming volumes of false positives that desensitize reviewers and slow legitimate business. Setting thresholds too high risks missing genuine matches with variant spellings. Organizations should calibrate thresholds based on their risk appetite and regulatory environment, typically starting with a sensitivity of 0.80-0.85 and adjusting based on operational experience.

List updates must be applied promptly. Sanctions designations take effect immediately upon publication, and screening against stale lists creates a compliance gap. Automated list ingestion pipelines with integrity verification (checksums, digital signatures) should process updates within hours of publication.

All screening decisions -- both matches and clearances -- must be documented with full audit trails. Regulators expect organizations to demonstrate not only that they screen but that they review matches thoroughly, document their reasoning for match dispositions, and retain records for the prescribed period (typically 5-7 years).

Batch screening of existing customer bases should be performed whenever lists are updated, not only at onboarding. A customer cleared at onboarding may subsequently be designated, and ongoing monitoring is a regulatory expectation across all major jurisdictions.

## Use Cases

Financial institutions screen all counterparties, beneficiaries, and transaction parties against sanctions lists before processing payments, opening accounts, or extending credit. Insurance companies screen policyholders and claimants. Trade finance providers screen buyers, sellers, vessels, and ports of call. Technology companies screen customers and end users, particularly for export-controlled products and services.

In the Prismatic Platform context, sanctions screening enriches EASM security ratings by identifying organizations with sanctions exposure in their supply chains. Intelligence fusion pipelines correlate screening results with other OSINT data sources to build comprehensive risk profiles. The NIS2 Directive's supply chain security requirements make sanctions screening relevant for critical infrastructure operators assessing their vendor ecosystems.

## Related Concepts

- [OSINT](@/glossary/osint.md) - Source methodology for accessing public sanctions data
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source correlation of screening results
- [NIS2 Directive](@/glossary/nis2.md) - Compliance framework requiring supply chain screening
- [EASM](@/glossary/easm.md) - Attack surface context enriching screening results
- [Security Rating](@/glossary/security-rating.md) - Scores incorporating sanctions screening outcomes
- [Entity Resolution](@/glossary/entity-resolution.md) - Deduplication technology underlying screening accuracy

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)