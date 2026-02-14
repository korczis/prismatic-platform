+++
title = "Podnikatel.cz"
weight = 41
[extra]
category = "czech"
type = "company"
module = "Podnikatel"
description = "Podnikatel.cz - Czech business information aggregator providing unified company profiles from multiple public registers"
has_api = false
url = "https://www.podnikatel.cz"
rate_limit = "Web scraping, no public API"
capabilities = ["Company Profile Aggregation", "ICO Lookup", "Business Activity Verification", "Address Validation", "Cross-Register Data", "Financial Overview"]
+++

## Overview

Podnikatel.cz is a prominent Czech business information aggregator that compiles company profiles from multiple public registers into a user-friendly format. It aggregates data from [ARES](@/osint/ares.md), [Justice.cz](@/osint/justice-cz.md), [RZP](@/osint/rzp.md), the [DPH](@/osint/dph.md) [registry](@/glossary/registry-otp.md), and other public sources into unified company profile pages. While not an official government register, Podnikatel.cz serves as a convenient single-access-point for Czech business intelligence.

For OSINT purposes, Podnikatel.cz is valuable as a rapid reconnaissance tool -- it provides a quick consolidated view of a Czech entity that would otherwise require queries across multiple separate registers. The platform covers approximately 2.7 million economic subjects and is frequently the first result in Czech company searches.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Company Details** | Name, ICO, DIC, legal form, date of incorporation |
| **Registered Address** | Current and historical addresses |
| **Business Activities** | NACE codes and trade license descriptions |
| **Statutory Bodies** | Directors, board members (from Justice.cz) |
| **Financial Summary** | Revenue range, employee count |
| **Trade Licenses** | Active licenses from [RZP](@/osint/rzp.md) |
| **VAT Status** | Registration status from [DPH](@/osint/dph.md) |
| **Contact Information** | Phone, email, website (where available) |

### Data Sources Aggregated

| Source | Data Provided |
|--------|---------------|
| **[ARES](@/osint/ares.md)** | ICO, DIC, NACE codes, legal form |
| **[Justice.cz](@/osint/justice-cz.md)** | Statutory bodies, shareholders |
| **[RZP](@/osint/rzp.md)** | Trade licenses |
| **[DPH](@/osint/dph.md)** | VAT registration status |
| **[RES](@/osint/res.md)** | Statistical classification |
| **[Datove Schranky](@/osint/datove-schranky.md)** | Data box existence |

## Integration with Prismatic

Podnikatel.cz serves as a supplementary data source within the Prismatic platform for rapid entity reconnaissance. For authoritative data, Prismatic queries the original registers directly.

```elixir
# Quick company profile lookup
{:ok, profile} = Podnikatel.get_profile("12345678")
# => %{
#   ico: "12345678",
#   name: "Example s.r.o.",
#   dic: "CZ12345678",
#   legal_form: "Spolecnost s rucenim omezenym",
#   address: "Vaclavske namesti 1, Praha 1, 110 00",
#   founded: ~D[2020-01-15],
#   activities: ["Vyroба, obchod a sluzby"],
#   statutory: ["Jan Novak - jednatel"],
#   vat_payer: true,
#   employee_range: "10-24",
#   data_box: "abc1234"
# }

# Search by company name
{:ok, results} = Podnikatel.search("Prismatic")

# Verify basic entity information
{:ok, verification} = Podnikatel.verify("12345678")
```

### Rapid Reconnaissance Pipeline

```elixir
defmodule PrismaticPerimeter.Reconnaissance.QuickLookup do
  @moduledoc """
  Provides rapid entity reconnaissance using aggregated sources
  before diving into authoritative register queries.
  """

  def quick_profile(ico) do
    # Stage 1: Rapid aggregated lookup
    {:ok, quick} = Podnikatel.get_profile(ico)

    # Stage 2: Verify with authoritative sources
    {:ok, ares} = Ares.get_by_ico(ico)

    {:ok, %{
      quick_profile: quick,
      ares_verified: ares,
      data_consistent: verify_consistency(quick, ares),
      next_steps: recommend_deep_dive(quick)
    }}
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required for basic access |
| **API** | No public API; web scraping required |
| **Rate Limit** | [Rate limiting](@/glossary/rate-limiting.md) on heavy scraping |
| **Data Format** | HTML (web only) |
| **Cost** | Free basic access; premium features available |
| **Coverage** | ~2.7 million Czech economic subjects |

## Use Cases

### Rapid Reconnaissance
- Quick first-look at an entity before deep-dive investigation
- Consolidated view across multiple registers in one page
- Contact information discovery (phone, email, web)
- Employee and revenue range estimation

### Data Validation
- Cross-reference aggregated data against authoritative sources
- Identify discrepancies between registers
- Quick address and activity verification

### Lead Generation
- Identify potential business partners or customers
- Regional and sector-based company search
- Competitor identification by business activity

## Related Sources

- [ARES](@/osint/ares.md) - Authoritative business register (primary source)
- [Justice.cz](@/osint/justice-cz.md) - Commercial register (statutory body data)
- [RZP](@/osint/rzp.md) - Trade licensing register
- [DPH](@/osint/dph.md) - VAT registration verification
- [RES](@/osint/res.md) - Statistical register data
- [Datove Schranky](@/osint/datove-schranky.md) - Data box verification
