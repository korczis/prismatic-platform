+++
title = "Clearbit"
weight = 45
[extra]
category = "global"
type = "company"
module = "Clearbit"
description = "Real-time company and person data enrichment API for business intelligence and lead qualification"
has_api = true
url = "https://clearbit.com"
rate_limit = "600 req/min (standard), higher for enterprise"
capabilities = ["Company Enrichment", "Person Enrichment", "Email Lookup", "Domain Intelligence", "Company Discovery", "Reveal (IP-to-Company)", "Prospector"]
+++

## Overview

Clearbit (now part of HubSpot) is a data enrichment platform that transforms minimal input -- an email address, a domain name, or an IP address -- into comprehensive company and person profiles in real time. The platform maintains enriched profiles on over 44 million companies and 350 million contacts, built from a combination of public web data, social media, government filings, and proprietary data partnerships.

The core value proposition for [OSINT](@/glossary/osint.md) is Clearbit's ability to resolve partial identifiers into full entity profiles. Given only an email address, Clearbit returns the person's full name, job title, employer, social profiles, and the employer's complete company profile including industry, size, revenue, technology stack, and location. This enrichment capability is invaluable for transforming sparse data points into actionable intelligence.

Clearbit's Reveal product is particularly noteworthy for visitor intelligence: it maps IP addresses to companies, identifying which organizations are visiting a website without requiring any form submission. This technology underpins many "de-anonymization" products in the B2B marketing space and is relevant for security-focused visitor intelligence systems.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Person Profiles** | Full name, title, employer, bio, social profiles, avatar |
| **Company Profiles** | Name, domain, industry, size, revenue, tech stack, location |
| **Email Enrichment** | Person + company profile from email address |
| **Domain Enrichment** | Full company profile from domain name |
| **IP-to-Company** | Resolve IP addresses to visiting company |
| **Technology Stack** | Software, platforms, and services detected on company domain |
| **Social Profiles** | LinkedIn, Twitter, Facebook, GitHub profiles |
| **Firmographics** | SIC/NAICS codes, employee ranges, revenue estimates |

### Enrichment Flow

```
Input: email@example.com
    |
    v
Person Enrichment --> Full name, title, social profiles
    |
    v
Company Enrichment --> Company name, industry, revenue, tech stack
    |
    v
Cross-reference with ARES, Crunchbase, ZoomInfo for full profile
```

## Integration with Prismatic

Clearbit provides real-time entity enrichment for the Prismatic intelligence pipeline, enabling instant profile building from minimal identifiers.

```elixir
# Enrich a person by email
{:ok, person} = Clearbit.enrich_person("john@example.com")
# => %{
#   id: "person_abc123",
#   email: "john@example.com",
#   full_name: "John Doe",
#   first_name: "John",
#   last_name: "Doe",
#   title: "Chief Technology Officer",
#   seniority: "executive",
#   company: %{name: "Example Corp", domain: "example.com"},
#   linkedin: "https://linkedin.com/in/johndoe",
#   twitter: "@johndoe",
#   github: "johndoe",
#   location: "Prague, Czech Republic",
#   bio: "CTO at Example Corp. Previously VP Engineering at..."
# }

# Enrich a company by domain
{:ok, company} = Clearbit.enrich_company("example.com")
# => %{
#   name: "Example Corp",
#   domain: "example.com",
#   category: %{industry: "Software", sector: "Technology"},
#   metrics: %{employees: 250, estimated_annual_revenue: "$10M-$50M"},
#   tech: ["aws", "postgresql", "elixir", "cloudflare"],
#   geo: %{city: "Prague", country: "Czech Republic"},
#   identifiers: %{us_ein: nil, czech_ico: "12345678"}
# }

# Reveal: IP to company
{:ok, revealed} = Clearbit.reveal("93.184.216.34")
# => %{company: %{name: "Edgecast", domain: "edgecast.com", ...}}

# Prospector: find contacts at a company
{:ok, contacts} = Clearbit.prospector("example.com",
  role: "engineering",
  seniority: "executive"
)

# Company discovery with filters
{:ok, companies} = Clearbit.discover(
  industry: "cybersecurity",
  geo: "Czech Republic",
  employees_min: 50,
  tech: "elixir"
)
```

### Entity Enrichment Pipeline

```elixir
defmodule PrismaticIntelligence.Enrichment.EntityResolver do
  @moduledoc """
  Resolves partial entity identifiers into comprehensive profiles
  using Clearbit enrichment as the primary data source.
  """

  def resolve_from_email(email) do
    with {:ok, person} <- Clearbit.enrich_person(email),
         {:ok, company} <- Clearbit.enrich_company(person.company.domain),
         {:ok, crunchbase} <- Crunchbase.search_organization(company.name) do
      {:ok, %{
        person: person,
        company: company,
        funding: extract_ok(crunchbase),
        data_sources: [:clearbit, :crunchbase],
        enrichment_confidence: calculate_confidence(person, company),
        enriched_at: DateTime.utc_now()
      }}
    end
  end

  def resolve_from_domain(domain) do
    with {:ok, company} <- Clearbit.enrich_company(domain),
         {:ok, tech_stack} <- extract_tech(company),
         {:ok, leadership} <- Clearbit.prospector(domain, seniority: "executive") do
      {:ok, %{
        company: company,
        technology: tech_stack,
        leadership: leadership,
        enriched_at: DateTime.utc_now()
      }}
    end
  end
end
```

## Rate Limits and Access

| Tier | Rate Limit | Features |
|------|-----------|----------|
| **Free** | 50 enrichments/month | Person + company enrichment |
| **Growth** | 600 req/min | Full enrichment API, Reveal |
| **Business** | 1,200 req/min | Prospector, Discovery, bulk enrichment |
| **Enterprise** | Custom | Custom data feeds, SLA, dedicated support |

### Authentication
API key required for all requests. Bearer token authentication via HTTP header.

## Use Cases

### Lead Intelligence
- Instantly enrich inbound leads from email addresses
- Score and qualify prospects based on company firmographics
- Identify decision-makers within target organizations

### Visitor Intelligence
- Map anonymous website visitors to companies via IP-to-company resolution
- Feed identified companies into [HAWKEYE](@/apps/prismatic-hawkeye.md) visitor profiles
- Track organizational interest in products and services

### OSINT Enrichment
- Transform email addresses into full person and company profiles
- Build comprehensive entity dossiers from minimal starting data
- Cross-reference enriched data with [ARES](@/osint/ares.md) and [Crunchbase](@/osint/crunchbase.md)

## Related Sources

- [Crunchbase](@/osint/crunchbase.md) - Startup funding and investor intelligence
- [ZoomInfo](@/osint/zoominfo.md) - B2B contact and organizational data
- [ARES](@/osint/ares.md) - Czech business register for entity verification
- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach exposure for enriched email addresses
- [LinkedIn Sales Navigator](@/osint/linkedin-sales.md) - Professional network context

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Entity enrichment for [security rating](@/glossary/security-rating.md)s
