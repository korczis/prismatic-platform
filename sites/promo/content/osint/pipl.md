+++
title = "Pipl"
weight = 46
[extra]
category = "global"
type = "social"
module = "Pipl"
description = "Deep people search engine aggregating identity data from public records, social media, and proprietary sources"
has_api = true
url = "https://pipl.com"
rate_limit = "Rate limits vary by contract tier"
capabilities = ["People Search", "Identity Resolution", "Email-to-Person Lookup", "Phone Lookup", "Social Profile Aggregation", "Address History", "Associated Identities"]
+++

## Overview

Pipl is the world's largest people search engine for identity verification and people intelligence, maintaining profiles on over 3 billion unique identity records. Unlike consumer people-search sites, Pipl is designed for professional investigators, compliance teams, and fraud analysts who need to resolve fragmented identity data into comprehensive person profiles.

Pipl's core technology is id[entity resolution](@/glossary/entity-resolution.md) -- the ability to take a single data point (email, phone, name, username) and link it to a complete identity profile by correlating data across public records, social media, deep web sources, and proprietary data partnerships. The platform excels at connecting online identities (social media accounts, email addresses, usernames) with real-world identities (full names, addresses, phone numbers, employment records).

For [OSINT](@/glossary/osint.md) investigations, Pipl is particularly valuable when starting with minimal information. An email address or phone number can unlock an entire identity graph including social media profiles across multiple platforms, historical addresses, associated phone numbers, and employment history. This makes Pipl a critical first step in person-focused investigations before drilling into more specialized sources.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Personal Information** | Full name, age, date of birth, gender |
| **Contact Data** | Email addresses, phone numbers (current and historical) |
| **Addresses** | Current and historical physical addresses |
| **Social Profiles** | LinkedIn, Facebook, Twitter, Instagram, GitHub, and 200+ networks |
| **Online Identities** | Usernames, aliases, profile URLs across platforms |
| **Employment** | Current and past employers, job titles |
| **Education** | Schools, degrees, graduation years |
| **Associated Identities** | Related persons, family members, roommates |

### Identity Resolution Model

```
Input: email@example.com OR +420123456789 OR "John Doe, Prague"
    |
    v
Pipl Identity Resolution Engine
    |
    v
Cross-reference: Public Records + Social Media + Deep Web + Proprietary Data
    |
    v
Output: Unified Identity Profile with confidence scores per data point
```

## Integration with Prismatic

Pipl provides deep person intelligence for the Prismatic platform's entity investigation pipeline, complementing corporate data from [Crunchbase](@/osint/crunchbase.md) and [ZoomInfo](@/osint/zoominfo.md) with personal identity context.

```elixir
# Search by email address
{:ok, person} = Pipl.search(email: "john.doe@example.com")
# => %{
#   possible_persons: 1,
#   person: %{
#     names: [%{first: "John", last: "Doe", display: "John Doe"}],
#     emails: [
#       %{address: "john.doe@example.com", type: "work"},
#       %{address: "jdoe@gmail.com", type: "personal"}
#     ],
#     phones: [%{number: "+420123456789", country_code: 420, type: "mobile"}],
#     addresses: [
#       %{city: "Prague", state: nil, country: "CZ", display: "Prague, Czech Republic"}
#     ],
#     jobs: [
#       %{title: "CTO", organization: "Example Corp", date_from: "2020"}
#     ],
#     social_profiles: [
#       %{network: "linkedin", url: "linkedin.com/in/johndoe"},
#       %{network: "github", url: "github.com/johndoe"},
#       %{network: "twitter", username: "@johndoe"}
#     ],
#     match_confidence: 0.97
#   }
# }

# Search by phone number
{:ok, person} = Pipl.search(phone: "+420123456789")

# Search by name and location
{:ok, results} = Pipl.search(
  first_name: "John",
  last_name: "Doe",
  city: "Prague",
  country: "CZ"
)

# Search by username
{:ok, person} = Pipl.search(username: "johndoe")

# Search by social profile URL
{:ok, person} = Pipl.search(url: "https://linkedin.com/in/johndoe")

# Bulk search for multiple identities
{:ok, results} = Pipl.search_batch([
  %{email: "person1@example.com"},
  %{phone: "+420987654321"},
  %{first_name: "Jane", last_name: "Smith", country: "CZ"}
])
```

### Person Investigation Pipeline

```elixir
defmodule PrismaticIntelligence.Investigation.PersonResolver do
  @moduledoc """
  Resolves person identities from minimal data points using Pipl
  as the primary identity resolution engine.
  """

  def resolve_person(identifier) do
    with {:ok, pipl_result} <- Pipl.search(identifier),
         {:ok, clearbit_data} <- enrich_with_clearbit(pipl_result),
         {:ok, breach_data} <- check_breaches(pipl_result) do
      {:ok, %{
        identity: pipl_result.person,
        corporate_context: clearbit_data,
        breach_exposure: breach_data,
        social_footprint: extract_social_footprint(pipl_result),
        confidence: pipl_result.person.match_confidence,
        data_sources: [:pipl, :clearbit, :haveibeenpwned],
        resolved_at: DateTime.utc_now()
      }}
    end
  end

  defp check_breaches(pipl_result) do
    emails = Enum.map(pipl_result.person.emails, & &1.address)

    breach_tasks = Enum.map(emails, fn email ->
      Task.async(fn -> HaveIBeenPwned.breaches(email) end)
    end)

    results = Task.await_many(breach_tasks, 15_000)
    {:ok, Enum.zip(emails, results) |> Enum.into(%{})}
  end
end
```

## Rate Limits and Access

| Tier | Features | Typical Use |
|------|----------|-------------|
| **Search API** | Single-person lookups | Investigators, analysts |
| **SEARCH API Pro** | Enhanced matching, more sources | Compliance teams |
| **Bulk API** | Batch identity resolution | Enterprise workflows |
| **Enterprise** | Custom integration, SLA | Large-scale operations |

### Authentication
API key required for all API requests. Enterprise contracts include enhanced matching confidence and additional data sources.

## Use Cases

### Identity Verification
- Resolve email addresses to full person profiles for KYC compliance
- Verify identity claims against aggregated public records
- Cross-reference with [ARES](@/osint/ares.md) for Czech business owner verification

### Fraud Investigation
- Link online identities to real-world persons
- Identify associated accounts and aliases across platforms
- Build identity graphs showing connections between suspects

### People Intelligence
- Discover social media presence across 200+ platforms from a single identifier
- Track employment history and organizational affiliations
- Map social networks and professional relationships

## Related Sources

- [Clearbit](@/osint/clearbit.md) - Company and person enrichment from email/domain
- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach exposure for discovered email addresses
- [Social Searcher](@/osint/social-searcher.md) - Social media monitoring and search
- [LinkedIn Sales Navigator](@/osint/linkedin-sales.md) - Professional network intelligence
- [ZoomInfo](@/osint/zoominfo.md) - B2B contact and organizational data

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Person identity enrichment
