+++
title = "ZoomInfo"
weight = 44
[extra]
category = "global"
type = "company"
module = "ZoomInfo"
description = "Enterprise B2B contact and company intelligence platform with deep organizational data"
has_api = true
url = "https://www.zoominfo.com"
rate_limit = "Rate limits vary by contract tier"
capabilities = ["Company Lookup", "Contact Search", "Organizational Charts", "Technology Profiling", "Intent Data", "Scoops (News/Events)", "Revenue Intelligence"]
+++

## Overview

ZoomInfo is the largest B2B contact and company intelligence platform, maintaining profiles on over 100 million business professionals and 14 million companies worldwide. The platform combines data from web crawling, email parsing partnerships, public filings, social media, and contributor networks to build comprehensive organizational profiles that include employee directories, technology stacks, org charts, and real-time buying intent signals.

For [OSINT](@/glossary/osint.md) practitioners, ZoomInfo provides a depth of organizational intelligence that is unavailable from public registries or standard search engines. The platform reveals internal organizational structures, identifies key decision-makers with verified contact information, and tracks personnel movements between companies. When combined with Crunchbase financial data and Czech [registry](@/glossary/registry-otp.md) information from [ARES](@/osint/ares.md), ZoomInfo completes the organizational intelligence picture with human capital data.

ZoomInfo's technology profiling capability (TechStack) identifies the software, platforms, and infrastructure that companies use, which is valuable for both competitive intelligence and security assessment. Knowing that a target organization runs specific software versions can inform [vulnerability assessment](@/glossary/vulnerability-assessment.md)s conducted through [Shodan](@/osint/shodan.md) or [Censys](@/osint/censys.md).

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Company Profiles** | Revenue, employee count, industry, location, subsidiaries |
| **Contact Records** | Name, title, email, phone, social profiles, job history |
| **Org Charts** | Hierarchical organizational structure |
| **Technology Stack** | Software, platforms, cloud services used by the company |
| **Intent Signals** | Real-time buying intent based on content consumption |
| **Scoops** | Funding events, leadership changes, expansions, layoffs |
| **Firmographics** | Industry codes (SIC/NAICS), company type, founding year |
| **Hierarchies** | Parent company, subsidiaries, and affiliate relationships |

### Data Collection Model

```
Web Crawling + Email Parsing + Public Records + Contributor Network + Social Media
    |               |               |                  |                 |
    v               v               v                  v                 v
    +-----------+-----------+-----------+-----------+-----------+
                |           ZoomInfo Data Lake          |
                +---+---+---+---+---+---+---+---+---+---+
                    |       |       |       |       |
                    v       v       v       v       v
               Contacts  Orgs   Tech   Intent  Scoops
```

## Integration with Prismatic

ZoomInfo integrates with the Prismatic platform as an organizational intelligence enrichment source, complementing entity data from Czech registries and financial intelligence from [Crunchbase](@/osint/crunchbase.md).

```elixir
# Search for a company
{:ok, company} = ZoomInfo.search_company("Example Corp")
# => %{
#   id: "z_123456",
#   name: "Example Corp",
#   website: "example.com",
#   revenue: 50_000_000,
#   revenue_range: "$10M - $50M",
#   employee_count: 250,
#   industry: "Computer Software",
#   sic_code: "7372",
#   naics_code: "511210",
#   founded_year: 2015,
#   headquarters: %{city: "Prague", country: "Czech Republic"},
#   parent_company: nil,
#   subsidiaries: ["Example Labs s.r.o.", "Example UK Ltd"]
# }

# Search for contacts at a company
{:ok, contacts} = ZoomInfo.search_contacts(
  company_name: "Example Corp",
  job_title: "CTO",
  department: "Engineering"
)

# Get technology stack
{:ok, tech_stack} = ZoomInfo.tech_stack("Example Corp")
# => %{
#   company: "Example Corp",
#   technologies: [
#     %{name: "AWS", category: "Cloud Infrastructure"},
#     %{name: "PostgreSQL", category: "Databases"},
#     %{name: "Elixir", category: "Programming Languages"},
#     %{name: "Cloudflare", category: "CDN/Security"}
#   ]
# }

# Get organizational chart
{:ok, org_chart} = ZoomInfo.org_chart("Example Corp")

# Get intent signals
{:ok, intent} = ZoomInfo.intent_data("Example Corp",
  topics: ["cybersecurity", "compliance"]
)

# Get company news and events
{:ok, scoops} = ZoomInfo.scoops("Example Corp")
```

### Organizational Intelligence Pipeline

```elixir
defmodule PrismaticIntelligence.Enrichment.OrganizationalProfile do
  @moduledoc """
  Builds comprehensive organizational profiles by combining ZoomInfo
  contact data with corporate and registry intelligence.
  """

  def build_profile(company_name) do
    tasks = [
      Task.async(fn -> ZoomInfo.search_company(company_name) end),
      Task.async(fn -> Crunchbase.search_organization(company_name) end),
      Task.async(fn -> ZoomInfo.tech_stack(company_name) end),
      Task.async(fn -> ZoomInfo.search_contacts(company_name: company_name, seniority: "c_suite") end)
    ]

    [company, crunchbase, tech, leadership] = Task.await_many(tasks, 20_000)

    {:ok, %{
      company: extract_ok(company),
      financial: extract_ok(crunchbase),
      technology: extract_ok(tech),
      leadership: extract_ok(leadership),
      profile_completeness: calculate_completeness(company, crunchbase, tech, leadership),
      generated_at: DateTime.utc_now()
    }}
  end
end
```

## Rate Limits and Access

| Tier | Access Level | Features |
|------|-------------|----------|
| **Community** | Limited | Basic company search, limited records |
| **Professional** | Standard | Contact data, company profiles, tech stack |
| **Advanced** | Extended | Intent data, org charts, enrichment API |
| **Elite** | Full | Bulk export, CRM integration, custom feeds |

### Authentication
OAuth 2.0 authentication required. Enterprise contracts include dedicated API credentials and support.

## Use Cases

### Organizational Mapping
- Build complete organizational charts for target companies
- Identify key decision-makers and their reporting structures
- Track personnel movements between companies over time

### Technology Intelligence
- Discover what software and platforms a company uses
- Identify potential security vulnerabilities based on known technology stack
- Cross-reference with [Shodan](@/osint/shodan.md) and [Censys](@/osint/censys.md) for exposed services

### Corporate Due Diligence
- Verify company size, revenue, and operational claims
- Map subsidiary and parent company relationships
- Cross-reference with [ARES](@/osint/ares.md) and [VR.cz](@/osint/vr-cz.md) for Czech entities

## Related Sources

- [Crunchbase](@/osint/crunchbase.md) - Startup funding and investor intelligence
- [ARES](@/osint/ares.md) - Czech business register for entity verification
- [Justice.cz](@/osint/justice-cz.md) - Czech Commercial Register for corporate filings
- [Shodan](@/osint/shodan.md) - Infrastructure scanning to validate technology profiles
- [LinkedIn Sales Navigator](@/osint/linkedin-sales.md) - Professional network intelligence

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Corporate entity risk assessment
