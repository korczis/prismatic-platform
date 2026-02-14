+++
title = "LinkedIn Sales Navigator"
weight = 48
[extra]
category = "global"
type = "social"
module = "LinkedinSales"
description = "Professional network intelligence platform for organizational mapping and personnel research across 900M+ members"
has_api = true
url = "https://business.linkedin.com/sales-solutions"
rate_limit = "Rate limits governed by LinkedIn API terms"
capabilities = ["Advanced People Search", "Company Intelligence", "Employee Discovery", "Organizational Mapping", "Lead Recommendations", "Account Alerts", "CRM Integration"]
+++

## Overview

LinkedIn Sales Navigator is the premium intelligence product built on LinkedIn's professional network of over 900 million members worldwide. While standard LinkedIn provides basic profile search, Sales Navigator unlocks advanced filtering, extended network visibility, and real-time alerts that make it the most comprehensive source of professional network intelligence available.

For [OSINT](@/glossary/osint.md) practitioners, Sales Navigator provides capabilities that no other data source can replicate: verified professional identities, self-reported employment histories, organizational structures, professional endorsements, and network connections. People actively maintain their LinkedIn profiles, making it one of the most current and accurate sources of employment and organizational data available.

The platform's advanced search allows filtering by company, title, seniority level, function, geography, industry, company size, and years in position. Combined with Boolean operators, this enables precision targeting that is essential for corporate intelligence, due diligence, and organizational mapping. When correlated with data from [ZoomInfo](@/osint/zoominfo.md) and [Pipl](@/osint/pipl.md), LinkedIn data provides the professional identity layer in a comprehensive person profile.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Professional Profiles** | Name, headline, summary, experience, education, skills |
| **Employment History** | Current and past positions with dates and descriptions |
| **Company Pages** | Employee count, industry, specialties, recent updates |
| **Connections** | Mutual connections, shared group memberships |
| **Recommendations** | Professional endorsements and recommendations |
| **Activity** | Posts, articles, comments, reactions |
| **Contact Info** | Email, phone, websites (if shared by user) |
| **Certifications** | Professional certifications and licenses |

### Professional Intelligence Depth

```
LinkedIn Sales Navigator Search
    |
    v
Filter: Title=CTO + Industry=Cybersecurity + Location=Czech Republic + Company Size=50-200
    |
    v
Results: Verified professionals with full career history
    |
    v
Cross-reference: ZoomInfo (org chart) + Pipl (personal identity) + Clearbit (enrichment)
    |
    v
Output: Complete professional intelligence dossier
```

## Integration with Prismatic

LinkedIn Sales Navigator feeds professional identity intelligence into the Prismatic platform's entity investigation and organizational mapping pipelines.

```elixir
# Search for professionals
{:ok, results} = LinkedinSales.search_people(
  keywords: "cybersecurity",
  title: "CISO",
  company_size: "51-200",
  geography: "Czech Republic",
  seniority: "CXO"
)
# => %{
#   total_results: 34,
#   people: [
#     %{name: "Jan Novak", headline: "CISO at Example Corp",
#       current_company: "Example Corp", location: "Prague",
#       connections: 500, shared_connections: 3,
#       profile_url: "linkedin.com/in/jannovak"}
#   ]
# }

# Search companies
{:ok, company} = LinkedinSales.search_company("Example Corp")
# => %{
#   name: "Example Corp",
#   industry: "Computer & Network Security",
#   employee_count: 150,
#   headquarters: "Prague, Czech Republic",
#   specialties: ["OSINT", "Threat Intelligence", "Compliance"],
#   recent_hires: 12,
#   growth_rate: "+15% YoY"
# }

# Get lead recommendations based on criteria
{:ok, leads} = LinkedinSales.recommended_leads(
  account: "Example Corp",
  role: "Engineering"
)

# Monitor account for changes
{:ok, alerts} = LinkedinSales.account_alerts("Example Corp")
# => [
#   %{type: :new_hire, person: "Jane Smith", title: "VP Engineering", date: ~D[2025-11-15]},
#   %{type: :departure, person: "Bob Jones", title: "CTO", date: ~D[2025-10-01]}
# ]

# Map organizational structure
{:ok, org} = LinkedinSales.organizational_map("Example Corp",
  departments: ["Engineering", "Security", "Product"]
)
```

### Organizational Intelligence Pipeline

```elixir
defmodule PrismaticIntelligence.Organization.LinkedinMapper do
  @moduledoc """
  Maps organizational structures using LinkedIn Sales Navigator data,
  enriched with ZoomInfo and Czech registry information.
  """

  def map_organization(company_name) do
    tasks = [
      Task.async(fn -> LinkedinSales.search_company(company_name) end),
      Task.async(fn -> LinkedinSales.search_people(company: company_name, seniority: "CXO") end),
      Task.async(fn -> ZoomInfo.search_company(company_name) end),
      Task.async(fn -> Ares.search(company_name) end)
    ]

    [linkedin_company, leadership, zoominfo, ares] = Task.await_many(tasks, 20_000)

    {:ok, %{
      company: extract_ok(linkedin_company),
      leadership: extract_ok(leadership),
      organizational_data: extract_ok(zoominfo),
      czech_registry: extract_ok(ares),
      org_completeness: assess_coverage(linkedin_company, zoominfo, ares),
      mapped_at: DateTime.utc_now()
    }}
  end
end
```

## Rate Limits and Access

| Tier | Features | Typical Use |
|------|----------|-------------|
| **Sales Navigator Core** | Advanced search, 20 InMail/month | Individual sales |
| **Sales Navigator Advanced** | Team features, CRM sync | Sales teams |
| **Sales Navigator Advanced Plus** | API access, bulk operations | Enterprise |
| **LinkedIn API** | Programmatic access | Platform integration |

### Authentication
OAuth 2.0 required. API access requires LinkedIn Marketing/Sales API partnership approval. Rate limits enforced per application and user.

## Use Cases

### Organizational Mapping
- Build complete organizational charts from LinkedIn employee profiles
- Track leadership changes and key departures in real-time
- Identify reporting structures and departmental composition

### Corporate Due Diligence
- Verify executive claims and employment history
- Assess organizational stability through turnover analysis
- Cross-reference leadership with [Justice.cz](@/osint/justice-cz.md) for Czech company directors

### Personnel Intelligence
- Identify key personnel in target organizations for engagement
- Track career movements between companies and industries
- Map professional networks and influence relationships

## Related Sources

- [ZoomInfo](@/osint/zoominfo.md) - B2B contact data and organizational charts
- [Clearbit](@/osint/clearbit.md) - Person and company enrichment from identifiers
- [Pipl](@/osint/pipl.md) - Deep people search across social platforms
- [Crunchbase](@/osint/crunchbase.md) - Company financial and funding intelligence
- [Justice.cz](@/osint/justice-cz.md) - Czech Commercial Register for director verification

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Organizational risk intelligence
