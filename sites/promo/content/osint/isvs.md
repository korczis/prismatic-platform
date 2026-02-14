+++
title = "ISVS"
weight = 42
[extra]
category = "czech"
type = "company"
module = "Isvs"
description = "Information System Registry of Public Administration (ISVS) - catalogue of Czech government information systems and their operators"
has_api = true
url = "https://www.isvs.cz"
rate_limit = "Public access, no official rate limit"
capabilities = ["IS Registry Search", "Operator Lookup", "System Classification", "Data Category Mapping", "Compliance Status", "Integration Points"]
+++

## Overview

ISVS (Informacni systemy verejne spravy) is the official [registry](@/glossary/registry-otp.md) of information systems operated by public administration entities in the Czech Republic, maintained under Act No. 365/2000 Coll. (on Public Administration Information Systems). Every government body operating an information system that processes citizen or business data must register it in ISVS, including system name, purpose, data categories processed, operating authority, and legal basis.

For [OSINT](@/glossary/osint.md) purposes, ISVS provides a unique intelligence layer: it maps the digital infrastructure of Czech public administration. Analysts can identify which systems exist, who operates them, what data they process, and how they interconnect. This is critical for understanding government data flows, identifying potential data sources for investigations, and assessing government digital maturity. For [NIS2](@/glossary/nis2.md) purposes, ISVS reveals critical information infrastructure operated by essential government services.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **System Name** | Official name and identifier of the information system |
| **Operator** | Public administration body operating the system |
| **Purpose** | Legal purpose and function of the system |
| **Data Categories** | Types of personal/business data processed |
| **Legal Basis** | Enabling legislation for the system |
| **Classification** | Critical infrastructure classification (where applicable) |
| **Integration** | Connections to other government systems |
| **Accessibility** | Public access level (public, restricted, internal) |

### System Categories

| Category | Examples | OSINT Relevance |
|----------|----------|----------------|
| **Core Registers** | ROB, ROS, RUIAN, RPP | Foundation of Czech e-government |
| **Sector Registers** | [ARES](@/osint/ares.md), Cadastre, ISIR | Primary OSINT data sources |
| **Administrative** | Data boxes, CzechPOINT | Government communication channels |
| **Specialized** | Health registries, education databases | Sector-specific intelligence |

## Integration with Prismatic

ISVS provides the government infrastructure mapping layer within the Prismatic platform, enabling understanding of Czech e-government architecture and data source identification.

```elixir
# Search information systems by name
{:ok, systems} = Isvs.search("evidence obyvatel")
# => [
#   %{
#     id: "ISVS-001234",
#     name: "Register of Inhabitants (ROB)",
#     operator: %{name: "Ministry of Interior", ico: "00007064"},
#     purpose: "Basic register of inhabitants",
#     data_categories: [:personal_data, :addresses, :citizenship],
#     legal_basis: "Act 111/2009 Coll.",
#     classification: :critical_infrastructure,
#     public_access: :restricted
#   }
# ]

# Search by operating authority
{:ok, systems} = Isvs.by_operator("00007064")

# Get full system details
{:ok, detail} = Isvs.get_system("ISVS-001234")

# List all systems processing specific data category
{:ok, systems} = Isvs.by_data_category(:personal_data)

# Get integration map (connected systems)
{:ok, integrations} = Isvs.integration_map("ISVS-001234")
```

### Government Infrastructure Assessment

```elixir
defmodule PrismaticPerimeter.NIS2.GovernmentInfrastructure do
  @moduledoc """
  Maps government information infrastructure for NIS2 assessment
  using ISVS registry data.
  """

  def map_critical_systems do
    with {:ok, all_systems} <- Isvs.search(classification: :critical_infrastructure) do
      systems = Enum.map(all_systems, fn sys ->
        {:ok, operator} = Ares.get_by_ico(sys.operator.ico)
        {:ok, integrations} = Isvs.integration_map(sys.id)

        %{
          system: sys,
          operator_details: operator,
          integration_count: length(integrations),
          data_sensitivity: classify_data_sensitivity(sys.data_categories),
          risk_assessment: assess_system_risk(sys, integrations)
        }
      end)

      {:ok, %{
        total_critical: length(systems),
        by_operator: group_by_operator(systems),
        integration_density: calculate_integration_density(systems),
        highest_risk: Enum.take(sort_by_risk(systems), 10)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required for public catalogue |
| **API** | Web interface; some data via open data portal |
| **Rate Limit** | No official limit |
| **Data Format** | HTML (web), XML (some exports) |
| **Cost** | Free access |
| **Coverage** | All registered public administration information systems |

## Use Cases

### Government Infrastructure Mapping
- Catalogue all government information systems
- Identify data sources for OSINT investigations
- Map system interconnections and data flows
- NIS2 critical information infrastructure assessment

### Data Source Discovery
- Identify which government systems hold specific data types
- Understand legal basis for data access
- Map public vs. restricted access systems
- Plan data acquisition strategies for investigations

### Digital Maturity Assessment
- Analyze government digitalization level
- Identify modernization opportunities
- Track system registration and decommissioning trends

## Related Sources

- [ARES](@/osint/ares.md) - One of the key systems registered in ISVS
- [Datove Schranky](@/osint/datove-schranky.md) - Government communication infrastructure
- [CUZK](@/osint/cuzk.md) - Land registry as major ISVS component
- [Hlidac Statu](@/osint/hlidac-statu.md) - Contracts for IT systems procurement
- [Verejne Zakazky](@/osint/verejne-zakazky.md) - Procurement for government IT
