+++
title = "ERU"
weight = 35
[extra]
category = "czech"
type = "company"
module = "Eru"
description = "Energy Regulatory Office (ERU) - registry of licensed energy market participants, pricing decisions, and regulatory data"
has_api = true
url = "https://www.eru.cz"
rate_limit = "Public license holder database"
capabilities = ["License Holder Search", "Price Decision Lookup", "Market Participant Verification", "Supported Source Registry", "Penalty Records", "Statistical Reports"]
+++

## Overview

ERU (Energeticky regulacni urad) is the Czech Republic's independent energy regulatory authority, operating under Act No. 458/2000 Coll. (Energy Act). ERU licenses and supervises all participants in the Czech electricity, gas, and heat supply markets. Every entity generating, transmitting, distributing, or trading electricity or gas in the Czech Republic must hold an ERU license, making this [registry](@/glossary/registry-otp.md) the authoritative source for energy sector entity verification.

For [OSINT](@/glossary/osint.md) purposes, ERU data reveals the structure of the Czech energy market -- who holds which licenses, renewable energy installations (supported sources), pricing decisions, and regulatory penalties. Combined with [ARES](@/osint/ares.md) corporate data and [CUZK](@/osint/cuzk.md) property records, it enables comprehensive energy sector intelligence.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Licenses** | Electricity, gas, heat supply license holders |
| **License Types** | Generation, transmission, distribution, trade, supply |
| **Supported Sources** | Renewable energy installations (OZE) with feed-in tariffs |
| **Pricing Decisions** | Regulated price rulings |
| **Penalties** | Regulatory penalties and sanctions |
| **Market Reports** | Annual reports on energy market state |
| **POZE** | Contributions to supported energy sources |

### License Categories

| License | Description | [NIS2](@/glossary/nis2.md) Relevance |
|---------|-------------|---------------|
| **Generation** | Electricity/heat production | Critical infrastructure |
| **Transmission** | High-voltage grid operation (CEPS) | Critical infrastructure |
| **Distribution** | Regional grid operation (CEZ, E.ON, PRE) | Critical infrastructure |
| **Trade** | Wholesale electricity/gas trading | Essential service |
| **Supply** | Retail supply to end customers | Essential service |
| **Gas Storage** | Underground gas storage facilities | Critical infrastructure |

## Integration with Prismatic

ERU provides the energy sector intelligence layer within the Prismatic platform, critical for NIS2 compliance assessment through [Prismatic Perimeter](@/apps/prismatic-perimeter.md).

```elixir
# Search license holders
{:ok, licenses} = Eru.search("CEZ")
# => [
#   %{
#     name: "CEZ a.s.",
#     ico: "45274649",
#     licenses: [
#       %{type: :generation, number: "110100001", valid_from: ~D[2006-01-01]},
#       %{type: :trade, number: "140900001", valid_from: ~D[2006-01-01]},
#       %{type: :supply, number: "121000001", valid_from: ~D[2006-01-01]}
#     ],
#     status: :active
#   }
# ]

# Verify specific license
{:ok, license} = Eru.verify_license("110100001")

# Get all license holders by type
{:ok, generators} = Eru.by_license_type(:generation)

# Search supported (renewable) energy sources
{:ok, renewables} = Eru.supported_sources(type: :solar, region: "Jihomoravsky")

# Get pricing decisions
{:ok, prices} = Eru.pricing_decisions(year: 2025, sector: :electricity)

# Check penalties
{:ok, penalties} = Eru.penalty_history("45274649")
```

### Energy Sector NIS2 Assessment

```elixir
defmodule PrismaticPerimeter.NIS2.EnergySectorAssessment do
  @moduledoc """
  Assesses NIS2 compliance for energy sector entities
  by combining ERU licensing data with security ratings.
  """

  def assess_energy_entity(ico) do
    with {:ok, licenses} <- Eru.search(ico),
         {:ok, company} <- Ares.get_full_details(ico),
         {:ok, security_rating} <- PrismaticPerimeter.security_rating(company.nazev) do
      nis2_category = classify_nis2_entity(licenses)

      {:ok, %{
        entity: company,
        energy_licenses: licenses,
        nis2_classification: nis2_category,
        security_rating: security_rating,
        compliance_gaps: identify_nis2_gaps(nis2_category, security_rating),
        critical_infrastructure: critical_infrastructure?(licenses)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required |
| **API** | License holder database publicly searchable |
| **Rate Limit** | No official limit |
| **Data Format** | HTML (web), PDF (decisions), XLS (reports) |
| **Cost** | Free access |
| **Coverage** | All energy market license holders in CZ |

## Use Cases

### Critical Infrastructure Mapping
- Identify all licensed energy infrastructure operators
- Map generation, transmission, and distribution networks
- Assess renewable energy deployment by region
- NIS2 essential entity identification

### Due Diligence
- Verify energy company license claims
- Check regulatory penalty history
- Cross-reference with [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md)
- Assess supported source portfolios for renewable energy companies

### Market Analysis
- Track new license applications and market entrants
- Monitor pricing decisions and regulatory changes
- Analyze renewable energy growth via supported source registry
- Combine with [CEDR](@/osint/cedr.md) for energy sector subsidies

## Related Sources

- [ARES](@/osint/ares.md) - Entity identification for energy companies
- [CTU](@/osint/ctu.md) - Telecom regulatory data (sister regulator)
- [CUZK](@/osint/cuzk.md) - Property records for energy infrastructure
- [CEDR](@/osint/cedr.md) - Energy sector subsidies and grants
- [Hlidac Statu](@/osint/hlidac-statu.md) - Public contract analysis for energy sector
- [UOHS](@/osint/uohs.md) - Competition cases in energy markets
