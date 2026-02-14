+++
title = "EU Sanctions"
weight = 30
[extra]
category = "eu"
type = "sanctions"
module = "EuSanctions"
description = "European Union Consolidated Sanctions List for compliance and entity screening"
has_api = true
url = "https://data.europa.eu/data/datasets/consolidated-list-of-persons-groups-and-entities-subject-to-eu-financial-sanctions"
rate_limit = "No official limit"
capabilities = ["Entity Search", "Person Search", "Vessel Search", "Sanctions Program Lookup", "Fuzzy Name Matching", "Regime Classification"]
+++

## Overview

The EU Consolidated Sanctions List is the authoritative dataset of all persons, groups, entities, and vessels subject to EU restrictive measures (financial sanctions). Maintained by the European Commission's Directorate-General for Financial Stability, Financial Services and Capital Markets Union (DG FISMA), this list consolidates sanctions across all EU regulations into a single searchable dataset.

For any organization operating within the European Union or dealing with EU-connected entities, screening against the EU sanctions list is not optional -- it is a legal obligation under EU regulations. Failure to comply carries severe penalties including criminal prosecution.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Persons** | Individuals subject to asset freezes and travel bans |
| **Entities** | Organizations, companies, groups under sanctions |
| **Vessels** | Ships subject to port entry bans or asset freezes |
| **Sanctions Programs** | Regime-specific sanctions (Russia, Iran, DPRK, etc.) |
| **Identifiers** | Passport numbers, national IDs, registration numbers |
| **Aliases** | Known aliases, transliterations, former names |
| **Addresses** | Known addresses and locations |
| **Designating Authority** | EU regulation reference for each listing |

### Sanctions Regimes (Major Programs)

| Regime | Target | Key Regulations |
|--------|--------|----------------|
| **Russia/Ukraine** | Russian government, oligarchs, entities | EU 269/2014, 833/2014 |
| **Iran** | Nuclear program related entities | EU 267/2012 |
| **DPRK** | North Korean government and entities | EU 329/2007 |
| **Syria** | Syrian government and associates | EU 36/2012 |
| **Belarus** | Lukashenko regime supporters | EU 765/2006 |
| **Terrorism** | Designated terrorist organizations | EU 2580/2001, 881/2002 |
| **Libya** | Former regime associates | EU 204/2011 |

## Integration with Prismatic

The EU Sanctions list is a core data source for the Prismatic platform's compliance screening pipeline, integrated with [Prismatic Compliance](/apps/prismatic-compliance/) and [Prismatic Perimeter](/apps/prismatic-perimeter/) security assessments.

```elixir
# Search by entity name (with fuzzy matching)
{:ok, results} = EuSanctions.search("Rosneft")
# => [
#   %{
#     entity_id: "EU-12345",
#     name: "Rosneft Oil Company",
#     type: :entity,
#     regime: "Russia/Ukraine",
#     regulation: "Council Regulation (EU) No 269/2014",
#     listed_on: ~D[2014-07-31],
#     reasons: "State-owned energy company supporting Russian government",
#     identifiers: [%{type: :registration, value: "1027700043502"}]
#   }
# ]

# Search by person name with fuzzy matching
{:ok, results} = EuSanctions.search_person("Vladimir", "Putin",
  fuzzy_threshold: 0.85
)

# Screen a list of entities (bulk screening)
{:ok, screening} = EuSanctions.screen_batch([
  %{name: "Entity A", country: "RU"},
  %{name: "Entity B", country: "IR"},
  %{name: "Entity C", country: "CZ"}
])
# => %{
#   matches: [%{input: "Entity A", match: "...", confidence: 0.92}],
#   clear: ["Entity C"],
#   review_required: ["Entity B"]
# }

# Get full sanctions list for a specific regime
{:ok, regime_list} = EuSanctions.get_regime("Russia/Ukraine")

# Download latest consolidated list
{:ok, full_list} = EuSanctions.download_consolidated_list(format: :xml)

# Check if specific identifiers are sanctioned
{:ok, check} = EuSanctions.check_identifier(type: :passport, value: "AB123456")
```

### Compliance Screening Pipeline

```elixir
defmodule PrismaticCompliance.Screening.SanctionsScreener do
  @moduledoc """
  Automated sanctions screening against EU and US lists.
  Mandatory for KYC/AML compliance.
  """

  def screen_entity(entity) do
    # Screen against both EU and OFAC simultaneously
    tasks = [
      Task.async(fn -> EuSanctions.search(entity.name, fuzzy_threshold: 0.80) end),
      Task.async(fn -> Ofac.search(entity.name, fuzzy_threshold: 0.80) end)
    ]

    [eu_results, ofac_results] = Task.await_many(tasks, 15_000)

    {:ok, %{
      entity: entity,
      eu_sanctions: categorize_results(eu_results),
      ofac_sanctions: categorize_results(ofac_results),
      overall_risk: calculate_sanctions_risk(eu_results, ofac_results),
      requires_manual_review: any_potential_matches?(eu_results, ofac_results),
      screening_timestamp: DateTime.utc_now(),
      next_screening_due: DateTime.add(DateTime.utc_now(), 30, :day)
    }}
  end

  defp categorize_results({:ok, results}) do
    %{
      exact_matches: Enum.filter(results, &(&1.confidence >= 0.95)),
      potential_matches: Enum.filter(results, &(&1.confidence >= 0.80 and &1.confidence < 0.95)),
      low_matches: Enum.filter(results, &(&1.confidence < 0.80))
    }
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (public dataset) |
| **Rate Limit** | No official limit |
| **Data Formats** | XML, CSV, PDF |
| **Update Frequency** | Updated within 24 hours of new EU regulations |
| **Cost** | Free (public EU data) |
| **API** | OpenData Portal + direct XML download |

### Data Sources
- EU Consolidated Financial Sanctions List (DG FISMA)
- Official Journal of the European Union (new designations)
- Council Decisions and Regulations

## Use Cases

### KYC/AML Compliance
- Mandatory screening for financial institutions
- Customer onboarding verification
- Ongoing monitoring of existing relationships
- Cross-reference with [OFAC](/osint/ofac/) for comprehensive coverage

### Supply Chain Due Diligence
- Vendor and supplier [sanctions screening](@/glossary/sanctions-screening.md)
- [NIS2](/apps/prismatic-compliance/) supply chain requirements
- Third-party risk management

### Corporate Intelligence
- Cross-reference with Czech registries ([ARES](/osint/ares/), [Justice.cz](/osint/justice-cz/))
- Beneficial owner sanctions exposure assessment
- Geopolitical risk analysis for business operations

## Related Sources

- [OFAC](/osint/ofac/) - US Treasury sanctions (SDN list)
- [ARES](/osint/ares/) - Czech business register for entity identification
- [Justice.cz](/osint/justice-cz/) - Czech Commercial Register for UBO data
- [VR.cz](/osint/vr-cz/) - Czech public registers with beneficial owners
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach data for sanctioned entities
