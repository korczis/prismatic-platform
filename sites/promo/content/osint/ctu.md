+++
title = "CTU"
weight = 36
[extra]
category = "czech"
type = "company"
module = "Ctu"
description = "Czech Telecommunication Office (CTU) - registry of telecom operators, spectrum licenses, numbering allocations, and regulatory decisions"
has_api = true
url = "https://www.ctu.cz"
rate_limit = "Public databases available"
capabilities = ["Operator Registry", "Spectrum License Search", "Numbering Plan Lookup", "Authorization Verification", "Penalty Records", "Market Analysis Data"]
+++

## Overview

CTU (Cesky telekomunikacni urad) is the Czech Republic's national regulatory authority for electronic communications and postal services, operating under Act No. 127/2005 Coll. (Electronic Communications Act). CTU maintains registries of all authorized telecom operators, spectrum license holders, numbering allocations, and regulatory decisions. Any entity providing electronic communications services or networks in the Czech Republic must notify CTU.

For [OSINT](@/glossary/osint.md) purposes, CTU data reveals the structure of the Czech telecommunications market -- who operates networks, holds spectrum licenses, and provides services. This is critical for [NIS2](@/glossary/nis2.md) compliance (telecom operators are essential service providers), competitive intelligence in the telecom sector, and infrastructure mapping. Combined with [ERU](@/osint/eru.md) energy data, CTU completes the critical infrastructure intelligence picture.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Authorized Operators** | All notified electronic communications providers |
| **Spectrum Licenses** | Radio frequency allocations and licenses |
| **Numbering Allocations** | Phone number blocks assigned to operators |
| **Internet Registrations** | ISP registrations and network identifiers |
| **Regulatory Decisions** | Price regulation, access obligations |
| **Market Analyses** | Relevant market definitions and SMP findings |
| **Penalties** | Fines for regulatory violations |
| **Quality Reports** | Service quality measurement data |

### Operator Categories

| Category | Description | NIS2 Relevance |
|----------|-------------|---------------|
| **MNO** | Mobile network operators (T-Mobile, O2, Vodafone) | Essential service |
| **MVNO** | Mobile virtual network operators | Essential service |
| **Fixed ISP** | Fixed broadband providers | Essential service |
| **Backbone** | Internet backbone and transit operators | Critical infrastructure |
| **Broadcasting** | Radio and TV broadcasting operators | Important entity |
| **Satellite** | Satellite communication providers | Important entity |

## Integration with Prismatic

CTU provides the telecommunications intelligence layer within the Prismatic platform, essential for NIS2 critical infrastructure mapping through [Prismatic Perimeter](@/apps/prismatic-perimeter.md).

```elixir
# Search authorized operators
{:ok, operators} = Ctu.search_operators("T-Mobile")
# => [
#   %{
#     name: "T-Mobile Czech Republic a.s.",
#     ico: "64949681",
#     authorization: :general,
#     services: [:mobile_voice, :mobile_data, :fixed_internet],
#     spectrum_licenses: [
#       %{band: "800 MHz", bandwidth: "2x10 MHz", expires: ~D[2029-11-01]},
#       %{band: "2100 MHz", bandwidth: "2x15 MHz", expires: ~D[2031-01-01]}
#     ],
#     status: :active
#   }
# ]

# Get all operators by service type
{:ok, isps} = Ctu.by_service_type(:fixed_internet)

# Search spectrum allocations
{:ok, spectrum} = Ctu.spectrum_allocations(band: "3500 MHz")

# Verify operator authorization
{:ok, auth} = Ctu.verify_authorization("64949681")

# Get numbering allocations for an operator
{:ok, numbers} = Ctu.numbering_allocations("64949681")

# Check penalty history
{:ok, penalties} = Ctu.penalty_history("64949681")

# Market analysis data
{:ok, market} = Ctu.market_analysis(:mobile_termination, year: 2025)
```

### Telecom NIS2 Assessment

```elixir
defmodule PrismaticPerimeter.NIS2.TelecomAssessment do
  @moduledoc """
  Assesses NIS2 compliance for telecom entities
  using CTU registration data and security ratings.
  """

  def assess_telecom_entity(ico) do
    with {:ok, operator} <- Ctu.search_operators(ico),
         {:ok, company} <- Ares.get_full_details(ico),
         {:ok, rating} <- PrismaticPerimeter.security_rating(company.nazev),
         {:ok, shodan_data} <- Shodan.search("org:\"#{company.nazev}\"") do
      {:ok, %{
        entity: company,
        telecom_authorization: operator,
        spectrum_assets: operator.spectrum_licenses,
        nis2_classification: classify_telecom_nis2(operator),
        security_rating: rating,
        exposed_infrastructure: analyze_shodan_exposure(shodan_data),
        compliance_assessment: assess_telecom_nis2(operator, rating)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required for public databases |
| **Rate Limit** | No official limit |
| **Data Format** | HTML (web), PDF (decisions), XLS (data exports) |
| **Cost** | Free access |
| **Coverage** | All authorized operators and spectrum holders in CZ |

## Use Cases

### Critical Infrastructure Mapping
- Identify all telecom infrastructure operators
- Map spectrum holdings and network coverage
- NIS2 essential entity identification
- Combine with [Shodan](@/osint/shodan.md) for infrastructure exposure assessment

### Competitive Intelligence
- Track new market entrants and operator registrations
- Monitor spectrum auctions and allocations
- Analyze market share through numbering allocations
- Compare service quality data across operators

### Due Diligence
- Verify telecom operator license claims
- Check regulatory penalty history
- Cross-reference with [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md)
- Assess spectrum asset portfolio value

## Related Sources

- [ERU](@/osint/eru.md) - Energy regulator (sister critical infrastructure authority)
- [ARES](@/osint/ares.md) - Entity identification for telecom companies
- [Shodan](@/osint/shodan.md) - Network infrastructure exposure assessment
- [Censys](@/osint/censys.md) - Certificate and service scanning for operators
- [Hlidac Statu](@/osint/hlidac-statu.md) - Public contracts for telecom entities
- [UOHS](@/osint/uohs.md) - Competition cases in telecom markets
