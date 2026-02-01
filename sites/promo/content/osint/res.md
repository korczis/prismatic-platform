+++
title = "RES"
weight = 31
[extra]
category = "czech"
type = "company"
module = "Res"
description = "Register of Economic Subjects (Registr ekonomickych subjektu) - statistical registry maintained by the Czech Statistical Office"
has_api = true
url = "https://apl.czso.cz/irsw/"
rate_limit = "Public web access, no official API rate limit"
capabilities = ["Entity Search", "NACE Classification", "Statistical Data", "Organizational Structure", "Employee Count", "Legal Form Lookup"]
+++

## Overview

RES (Registr ekonomickych subjektu) is the statistical register of all economic subjects in the Czech Republic, maintained by the Czech Statistical Office (Cesky statisticky urad, CSU) under Act No. 89/1995 Coll. (on State Statistical Service). Unlike [ARES](@/osint/ares.md), which aggregates data from administrative registers, RES provides the statistical classification view of the Czech economy -- NACE activity codes, organizational structure, employee count categories, and institutional sector classification.

RES is the authoritative source for economic activity classification in the Czech Republic. Every entity assigned an ICO (Company ID) is recorded in RES with standardized statistical classifications. This makes RES invaluable for industry analysis, economic research, competitor mapping, and sector-level OSINT. The register contains approximately 2.8 million economic subjects, including active and inactive entities.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **ICO** | Company identification number |
| **Entity Name** | Official name |
| **Legal Form** | Standardized legal form code (CZ-NACE) |
| **NACE Activities** | Primary and secondary economic activity codes |
| **Employee Category** | Employee count range (0, 1-5, 6-9, ..., 5000+) |
| **Institutional Sector** | ESA 2010 institutional sector classification |
| **Address** | Registered seat with RUIAN code |
| **Founding Date** | Date of creation |
| **Dissolution Date** | Date of dissolution (if applicable) |
| **Organizational Form** | Legal organizational structure |

### Key Classifications

| Classification | Standard | Purpose |
|---------------|----------|---------|
| **CZ-NACE** | Based on EU NACE Rev. 2 | Economic activity classification |
| **CZ-COPNI** | National classification | Institutional sector |
| **Legal Form** | CSU codelist | Legal entity type (s.r.o., a.s., etc.) |
| **Size Category** | CSU bands | Employee count categorization |

## Integration with Prismatic

RES provides the statistical and industry classification layer within the Prismatic platform, enabling sector analysis and competitor mapping alongside entity data from [ARES](@/osint/ares.md).

```elixir
# Search by ICO
{:ok, entity} = Res.get("12345678")
# => %{
#   ico: "12345678",
#   name: "Example s.r.o.",
#   legal_form: %{code: "112", name: "Spolecnost s rucenim omezenym"},
#   nace_primary: %{code: "62010", name: "Computer programming activities"},
#   nace_secondary: [
#     %{code: "62020", name: "Information technology consultancy"},
#     %{code: "63110", name: "Data processing, hosting"}
#   ],
#   employee_category: "10-19",
#   institutional_sector: "S.11002",
#   address: %{municipality: "Praha", district: "Praha 1"},
#   founded: ~D[2020-01-15],
#   status: :active
# }

# Search by NACE code (find all entities in a sector)
{:ok, entities} = Res.by_nace("62010", municipality: "Praha")

# Search by name
{:ok, results} = Res.search(name: "Prismatic")

# Get sector statistics
{:ok, stats} = Res.sector_stats("62", municipality: "Praha")
# => %{total_entities: 12_456, active: 9_870, by_size: %{...}}

# Employee count distribution for a NACE code
{:ok, distribution} = Res.employee_distribution("62010")
```

### Industry Intelligence Pipeline

```elixir
defmodule PrismaticPerimeter.Intelligence.IndustryAnalysis do
  @moduledoc """
  Analyzes industry sectors using RES statistical data
  combined with financial intelligence from other registers.
  """

  def sector_analysis(nace_code, region \\ nil) do
    with {:ok, entities} <- Res.by_nace(nace_code, municipality: region),
         {:ok, stats} <- Res.sector_stats(nace_code, municipality: region) do
      # Enrich top entities with ARES data
      top_entities = entities
        |> Enum.filter(&(&1.employee_category in ["50-99", "100-249", "250+"]))
        |> Enum.map(fn entity ->
          {:ok, ares} = Ares.get_full_details(entity.ico)
          Map.put(entity, :ares_data, ares)
        end)

      {:ok, %{
        sector: nace_code,
        region: region,
        statistics: stats,
        top_entities: top_entities,
        concentration: calculate_sector_concentration(entities),
        growth_indicators: analyze_founding_trends(entities)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required |
| **API** | Web interface at apl.czso.cz; ARES integration for ICO lookups |
| **Rate Limit** | No official limit |
| **Data Format** | HTML (web), integrated via ARES XML |
| **Cost** | Free access |
| **Coverage** | ~2.8 million economic subjects |

## Use Cases

### Competitor Mapping
- Identify all competitors in a NACE sector and region
- Analyze sector size distribution and concentration
- Track new entrants and exits in specific industries
- Combine with [ARES](@/osint/ares.md) for financial details

### Economic Research
- Sector-level employment analysis
- Regional economic structure mapping
- Entity creation and dissolution trend tracking
- Cross-reference with [CEDR](@/osint/cedr.md) subsidy data by sector

### Due Diligence
- Verify claimed business activities against registered NACE codes
- Compare entity size claims with registered employee category
- Cross-reference legal form with [Justice.cz](@/osint/justice-cz.md) registration

## Related Sources

- [ARES](@/osint/ares.md) - Administrative entity register with financial data
- [Justice.cz](@/osint/justice-cz.md) - Commercial register details
- [RZP](@/osint/rzp.md) - Trade licensing register
- [CEDR](@/osint/cedr.md) - Subsidy data by sector
- [Datove Schranky](@/osint/datove-schranky.md) - Entity existence verification
