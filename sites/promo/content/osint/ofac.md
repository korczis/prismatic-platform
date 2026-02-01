+++
title = "OFAC SDN List"
weight = 31
[extra]
category = "sanctions"
type = "sanctions"
module = "Ofac"
description = "US Treasury OFAC Specially Designated Nationals and Blocked Persons List"
has_api = true
url = "https://sanctionssearch.ofac.treas.gov"
rate_limit = "No official limit"
capabilities = ["SDN Search", "Entity Screening", "Fuzzy Name Matching", "Program Lookup", "Consolidated Screening", "Vessel Search", "Address Search"]
+++

## Overview

The Office of Foreign Assets Control (OFAC) of the US Department of Treasury administers and enforces economic and trade sanctions programs. The Specially Designated Nationals and Blocked Persons List (SDN List) identifies individuals, companies, and entities whose assets are blocked and with whom US persons are generally prohibited from dealing.

OFAC sanctions have extraterritorial reach: any transaction touching the US financial system or involving US persons is subject to OFAC compliance. This makes the SDN list relevant for organizations worldwide, not just those based in the United States.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **SDN Entries** | Individuals, entities, and vessels designated by OFAC |
| **Programs** | 30+ sanctions programs (SDGT, UKRAINE-EO, IRAN, etc.) |
| **Aliases** | Known aliases, alternate names, transliterations |
| **Identifiers** | Passport, tax ID, registration numbers, SWIFT codes |
| **Addresses** | Known addresses and jurisdictions |
| **Vessels** | Ship names, IMO numbers, flags, tonnage |
| **Aircraft** | Tail numbers, serial numbers, operators |
| **Digital Currency** | Cryptocurrency wallet addresses |

### Major Sanctions Programs

| Program | Code | Target |
|---------|------|--------|
| **Global Terrorism** | SDGT | Designated terrorist organizations |
| **Ukraine/Russia** | UKRAINE-EO13661/13662/13685 | Russian government, oligarchs |
| **Iran** | IRAN/IFSR/IRGC | Iranian government, IRGC |
| **North Korea** | DPRK | North Korean entities |
| **Narcotics** | SDNTK | Drug trafficking organizations |
| **Cyber** | CYBER2 | Malicious cyber actors |
| **Global Magnitsky** | GLOMAG | Human rights abusers |

### Consolidated Screening List (CSL)

OFAC also contributes to the US Government's Consolidated Screening List, which aggregates:
- OFAC SDN List
- OFAC Sectoral Sanctions (SSI)
- BIS Entity List
- BIS Denied Persons
- BIS Unverified List
- State Department lists

## Integration with Prismatic

OFAC screening is integrated into the Prismatic compliance pipeline alongside [EU Sanctions](/osint/eu-sanctions/), providing comprehensive dual-jurisdiction sanctions coverage.

```elixir
# Search SDN list by name
{:ok, results} = Ofac.search("Rosneft", fuzzy_threshold: 0.85)
# => [
#   %{
#     sdn_id: "12345",
#     name: "ROSNEFT OIL COMPANY",
#     type: :entity,
#     program: "UKRAINE-EO13662",
#     country: "Russia",
#     listed_on: ~D[2014-07-16],
#     remarks: "Executive Order 13662 Directive 2",
#     identifiers: [
#       %{type: :registration_number, value: "1027700043502"},
#       %{type: :swift_bic, value: "ROSNRUMM"}
#     ],
#     addresses: [%{city: "Moscow", country: "Russia"}]
#   }
# ]

# Search by identifier (passport, tax ID, etc.)
{:ok, results} = Ofac.search_identifier(type: :passport, value: "AB123456")

# Full consolidated screening list search
{:ok, results} = Ofac.search_consolidated("Entity Name",
  lists: [:sdn, :ssi, :bis_entity],
  fuzzy_threshold: 0.80
)

# Screen multiple entities in batch
{:ok, screening} = Ofac.screen_batch([
  %{name: "Company A", country: "RU"},
  %{name: "Person B", type: :individual},
  %{name: "Company C", country: "US"}
])

# Download latest SDN list
{:ok, sdn_list} = Ofac.download_sdn(format: :xml)

# Search by program
{:ok, program_entries} = Ofac.get_program("UKRAINE-EO13662")

# Check cryptocurrency addresses
{:ok, check} = Ofac.check_crypto_address("bc1q...")
```

### Dual-Jurisdiction Screening Pipeline

```elixir
defmodule PrismaticCompliance.Screening.DualJurisdictionScreener do
  @moduledoc """
  Comprehensive sanctions screening against both EU and US sanctions lists.
  Required for entities with transatlantic business relationships.
  """

  def comprehensive_screen(entity) do
    # Parallel screening against all lists
    tasks = [
      Task.async(fn -> Ofac.search(entity.name, fuzzy_threshold: 0.80) end),
      Task.async(fn -> Ofac.search_consolidated(entity.name, lists: [:ssi, :bis_entity]) end),
      Task.async(fn -> EuSanctions.search(entity.name, fuzzy_threshold: 0.80) end)
    ]

    [sdn, consolidated, eu] = Task.await_many(tasks, 20_000)

    matches = collect_all_matches(sdn, consolidated, eu)

    {:ok, %{
      entity: entity,
      screening_result: if(Enum.empty?(matches), do: :clear, else: :hit),
      ofac_sdn: extract_ok(sdn),
      ofac_consolidated: extract_ok(consolidated),
      eu_sanctions: extract_ok(eu),
      total_matches: length(matches),
      highest_confidence: highest_confidence(matches),
      action_required: determine_action(matches),
      screening_id: generate_screening_id(),
      timestamp: DateTime.utc_now()
    }}
  end

  defp determine_action(matches) do
    cond do
      Enum.any?(matches, &(&1.confidence >= 0.95)) -> :block_and_report
      Enum.any?(matches, &(&1.confidence >= 0.80)) -> :manual_review
      Enum.any?(matches, &(&1.confidence >= 0.60)) -> :enhanced_due_diligence
      true -> :clear
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (public dataset) |
| **Rate Limit** | No official limit (responsible use expected) |
| **Data Formats** | XML, CSV, JSON (via CSL API) |
| **Update Frequency** | Updated as new designations are published |
| **Cost** | Free (US Government public data) |
| **CSL API** | `https://api.trade.gov/consolidated_screening_list` |

### Data Access Methods
- **Direct Download**: XML/CSV from OFAC website
- **Sanctions Search Tool**: Web-based search at sanctionssearch.ofac.treas.gov
- **CSL API**: RESTful API from trade.gov (includes all US screening lists)
- **OFAC SDN Advanced**: Structured XML with full metadata

## Use Cases

### KYC/AML Compliance
- Customer and counterparty screening (mandatory for US-connected transactions)
- Ongoing monitoring with periodic rescreening
- Combined with [EU Sanctions](/osint/eu-sanctions/) for comprehensive coverage

### Transaction Monitoring
- Real-time payment screening against SDN list
- Cryptocurrency transaction compliance (OFAC lists crypto addresses)
- Trade finance document screening

### Corporate Due Diligence
- M&A target sanctions exposure assessment
- Board member and UBO screening
- Cross-reference with [Czech registries](/osint/ares/) for CEE operations
- Supply chain compliance for [NIS2](/apps/prismatic-compliance/) requirements

## Related Sources

- [EU Sanctions](/osint/eu-sanctions/) - European Union sanctions list
- [ARES](/osint/ares/) - Czech business register for entity identification
- [Justice.cz](/osint/justice-cz/) - Czech Commercial Register for UBO verification
- [VR.cz](/osint/vr-cz/) - Czech public registers with beneficial ownership
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach data for compliance investigations
