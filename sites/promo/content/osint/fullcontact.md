+++
title = "FullContact"
weight = 28
[extra]
category = "global"
type = "social"
module = "FullContact"
description = "Person and company identity resolution and enrichment platform"
has_api = true
url = "https://www.fullcontact.com"
rate_limit = "100 req/min (free), 600 req/min (premium), custom (enterprise)"
capabilities = ["Person Enrichment", "Company Enrichment", "Identity Resolution", "Social Profile Discovery", "Audience Insights", "Contact Verification", "Entity Matching", "Data Append"]
+++

## Overview

FullContact is an id[entity resolution](@/glossary/entity-resolution.md) and data enrichment platform that transforms fragmented contact information into complete person and company profiles. Given a single identifier -- an email address, phone number, social handle, or physical address -- FullContact returns a comprehensive profile including demographic information, social media accounts, employment history, and company affiliations.

FullContact's identity graph connects over 3 billion person records with 200+ billion data points, resolving fragmented identities across multiple data sources. This makes it the industry standard for person enrichment in CRM systems, marketing platforms, and increasingly in [OSINT](@/glossary/osint.md) investigation workflows where building a complete profile from partial information is essential.

Within the Prismatic Platform, FullContact serves as the primary person enrichment engine, transforming email addresses discovered by [Hunter.io](@/osint/hunter.md) into complete identity profiles for organizational mapping and investigation workflows.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Full Name** | First, middle, last name with confidence score |
| **Social Profiles** | LinkedIn, Twitter, Facebook, GitHub, and 100+ networks |
| **Employment** | Current and past employers, job titles, seniority |
| **Location** | City, state, country with geocoding |
| **Demographics** | Age range, gender, interests |
| **Photos** | Profile photos from social media accounts |
| **Company** | Employer details with domain, industry, size |
| **Education** | School, degree, graduation year |
| **Bio** | Aggregated biography from social profiles |
| **Communication Channels** | Email, phone, social handles, website |

### Identity Resolution

FullContact resolves identities across data silos:
```
Input: email "john@example.com"
  -> Resolves to Person Record ID: fc-abc123
  -> Links: LinkedIn profile, Twitter handle, GitHub account
  -> Enriches: Full name, employer, title, location, photo
  -> Matches: Phone +1-555-0123, address 123 Main St
```

## Integration with Prismatic

FullContact integrates with the [OSINT Core](@/apps/prismatic-osint-core.md) person enrichment pipeline, providing identity resolution for investigation and organizational mapping workflows.

```elixir
# Enrich a person by email
{:ok, person} = FullContact.enrich_person(email: "john.doe@example.com")
# => %{
#   full_name: "John Doe",
#   age_range: "30-39",
#   gender: "male",
#   location: %{city: "San Francisco", state: "CA", country: "US"},
#   employment: [
#     %{name: "Example Corp", title: "Senior Engineer", current: true,
#       domain: "example.com"}
#   ],
#   social_profiles: [
#     %{type: "linkedin", url: "https://linkedin.com/in/johndoe", username: "johndoe"},
#     %{type: "github", url: "https://github.com/johndoe", username: "johndoe"},
#     %{type: "twitter", url: "https://twitter.com/johndoe", username: "johndoe"}
#   ],
#   photos: [%{url: "https://...", type: "linkedin"}],
#   bio: "Senior software engineer passionate about distributed systems..."
# }

# Enrich by phone number
{:ok, person} = FullContact.enrich_person(phone: "+14155550123")

# Enrich by social handle
{:ok, person} = FullContact.enrich_person(twitter: "johndoe")

# Enrich a company
{:ok, company} = FullContact.enrich_company(domain: "example.com")
# => %{
#   name: "Example Corp",
#   domain: "example.com",
#   industry: "Technology",
#   employees: "201-500",
#   founded: 2010,
#   location: %{city: "San Francisco", state: "CA"},
#   social_profiles: [%{type: "linkedin", url: "https://..."}],
#   tech_stack: ["AWS", "React", "Python"],
#   annual_revenue: "$10M-50M"
# }

# Identity resolution (match across identifiers)
{:ok, resolved} = FullContact.resolve(
  email: "john@example.com",
  phone: "+14155550123",
  name: %{first: "John", last: "Doe"}
)
```

### Person Investigation Pipeline

```elixir
defmodule PrismaticOsint.Investigation.PersonProfiler do
  @moduledoc """
  Builds comprehensive person profiles by combining FullContact
  enrichment with email intelligence and breach data.
  """

  def build_profile(email) do
    with {:ok, person} <- FullContact.enrich_person(email: email),
         {:ok, rep} <- EmailRep.query(email),
         {:ok, breaches} <- Hibp.check_email(email),
         {:ok, company} <- enrich_employer(person) do
      {:ok, %{
        identity: person,
        email_reputation: rep.reputation,
        breach_exposure: length(breaches),
        social_footprint: length(person.social_profiles),
        employer: company,
        risk_assessment: assess_person_risk(person, rep, breaches),
        investigation_leads: generate_investigation_leads(person)
      }}
    end
  end

  defp enrich_employer(%{employment: [%{domain: domain} | _]}) do
    FullContact.enrich_company(domain: domain)
  end

  defp enrich_employer(_), do: {:ok, nil}
end
```

## Rate Limits and Access

| Tier | Requests/Min | Enrichments/Month | Features |
|------|-------------|-------------------|----------|
| **Free** | 100 | 100 | Person and company enrichment |
| **Essentials** | 300 | 2,500 | Identity resolution, batch |
| **Premium** | 600 | 25,000 | Full API, webhooks, analytics |
| **Enterprise** | Custom | Unlimited | Private identity graph, SLA |

### Authentication
API key required via `Authorization: Bearer` header. Free tier available with registration.

## Use Cases

### OSINT Investigation
- Build complete profiles from partial identifiers (email, phone, name)
- Map organizational structures by enriching [Hunter.io](@/osint/hunter.md) discovered emails
- Identify key decision-makers for social engineering assessments

### Due Diligence
- Verify person identities for KYC/AML compliance
- Cross-reference with [OpenCorporates](@/osint/open-corporates.md) for corporate role verification
- Validate executive profiles for M&A intelligence

### Security Assessment
- Map target organization personnel for phishing simulation planning
- Identify high-value targets based on role and access level
- Correlate with [DeHashed](@/osint/dehashed.md) for credential exposure of key personnel

## Related Sources

- [Hunter.io](@/osint/hunter.md) - Email discovery feeding person enrichment
- [EmailRep](@/osint/emailrep.md) - Email reputation scoring
- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach exposure for discovered persons
- [OpenCorporates](@/osint/open-corporates.md) - Corporate entity and officer verification
- [Intelligence X](@/osint/intelligencex.md) - Deep search for person-related data exposure
