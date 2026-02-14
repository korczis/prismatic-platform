+++
title = "Datove Schranky"
weight = 29
[extra]
category = "czech"
type = "company"
module = "DatoveSchranky"
description = "Czech Data Box Register (ISDS) - official electronic communication system for legal entities and public administration"
has_api = true
url = "https://www.mojedatovaschranka.cz"
rate_limit = "Public search available, ISDS API for authorized access"
capabilities = ["Data Box Search", "Entity Verification", "Box Status Check", "Organization Type Lookup", "Activity Verification", "Address Correlation"]
+++

## Overview

Datove Schranky (Data Boxes, formally ISDS - Informacni system datovych schranek) is the Czech Republic's mandatory electronic communication system established by Act No. 300/2008 Coll. Every legal entity registered in the Czech Republic is required to have a data box, and all official communication with public authorities must flow through this system. Since 2009, data boxes have replaced registered mail for official communications, making this register a uniquely reliable indicator of entity existence and activity.

For [OSINT](@/glossary/osint.md) purposes, the data box register provides an independent verification [channel](@/glossary/channel.md): if a legal entity exists and is active, it must have an active data box. The register also reveals entity type classification, registered address, and box status (active, inactive, made inaccessible). The absence of a data box for a claimed legal entity is an immediate red flag.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Data Box ID** | Unique 7-character alphanumeric identifier |
| **Entity Name** | Official name as registered |
| **ICO** | Company identification number |
| **Entity Type** | Legal entity, public authority, natural person (business) |
| **Address** | Registered address |
| **Box Status** | Active, inactive, made inaccessible |
| **Activity Type** | Business, public authority, profession |
| **Accessibility** | Whether box accepts commercial messages |

### Data Box Types

| Type | Czech | Mandatory | Typical Entities |
|------|-------|-----------|-----------------|
| **OVM** | Organ verejne moci | Yes | Government bodies, municipalities |
| **PO** | Pravnicka osoba | Yes | Companies, associations |
| **PFO** | Podnikajici fyzicka osoba | Conditional | Self-employed individuals |
| **FO** | Fyzicka osoba | No | Natural persons (voluntary) |

## Integration with Prismatic

The Data Box Register provides an independent entity existence verification layer within the Prismatic platform, complementing [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md) data.

```elixir
# Search data box by entity name
{:ok, results} = DatoveSchranky.search("Prismatic s.r.o.")
# => [
#   %{
#     data_box_id: "abc1234",
#     name: "Prismatic s.r.o.",
#     ico: "12345678",
#     type: :po,
#     address: "Vaclavske namesti 1, Praha 1, 110 00",
#     status: :active,
#     accepts_commercial: true
#   }
# ]

# Lookup by ICO
{:ok, box} = DatoveSchranky.by_ico("12345678")

# Check box status
{:ok, status} = DatoveSchranky.status("abc1234")
# => %{active: true, accessible: true, type: :po}

# Verify entity existence through data box
{:ok, verified} = DatoveSchranky.verify_entity("12345678")
# => %{exists: true, active: true, data_box_id: "abc1234", type: :po}

# Search public authority data boxes
{:ok, authorities} = DatoveSchranky.search(type: :ovm, query: "Prague")

# Batch verification
{:ok, results} = DatoveSchranky.batch_verify(["12345678", "87654321", "11223344"])
```

### Entity Existence Verification Pipeline

```elixir
defmodule PrismaticPerimeter.Verification.EntityExistence do
  @moduledoc """
  Multi-source entity existence verification combining data box,
  ARES, and commercial register data.
  """

  def verify_entity(ico) do
    tasks = [
      Task.async(fn -> DatoveSchranky.verify_entity(ico) end),
      Task.async(fn -> Ares.get_by_ico(ico) end),
      Task.async(fn -> JusticeCz.get_company(ico) end),
      Task.async(fn -> Rzp.get_licenses(ico) end)
    ]

    [ds, ares, justice, rzp] = Task.await_many(tasks, 15_000)

    {:ok, %{
      ico: ico,
      data_box_active: match?({:ok, %{active: true}}, ds),
      ares_registered: match?({:ok, _}, ares),
      commercial_register: match?({:ok, _}, justice),
      trade_licenses: match?({:ok, _}, rzp),
      confidence: calculate_confidence(ds, ares, justice, rzp),
      anomalies: detect_anomalies(ds, ares, justice, rzp)
    }}
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | Public search free; ISDS API requires certificate |
| **Rate Limit** | No official limit for public search |
| **Data Format** | HTML (web search), XML (ISDS API) |
| **Cost** | Public search free; ISDS integration requires setup |
| **Coverage** | All mandatory data box holders (1M+ entities) |

## Use Cases

### Entity Verification
- Independent confirmation of legal entity existence
- Cross-verify company data from [ARES](@/osint/ares.md) and [Justice.cz](@/osint/justice-cz.md)
- Detect shell companies (registered but no active data box)
- Verify address consistency across registers

### Communication Intelligence
- Determine official communication channel for legal entities
- Verify government body data box IDs before submission
- Track entity status changes (active to inactive transitions)

### Due Diligence
- Include data box status in comprehensive entity checks
- Red-flag entities missing mandatory data boxes
- Verify self-employed individual registrations

## Related Sources

- [ARES](@/osint/ares.md) - Primary entity identification register
- [Justice.cz](@/osint/justice-cz.md) - Commercial register cross-reference
- [RZP](@/osint/rzp.md) - Trade license verification
- [VR.cz](@/osint/vr-cz.md) - Unified public register portal
- [RES](@/osint/res.md) - Register of Economic Subjects
