+++
title = "Email Intelligence Hub"
weight = 61
[extra]
category = "universal"
type = "email"
module = "EmailIntelligence"
description = "Multi-source email analysis aggregating verification, breach exposure, reputation, and social profiles into unified intelligence"
has_api = true
url = "https://emailrep.io"
rate_limit = "Varies by underlying source, internally managed"
capabilities = ["Email Verification", "Breach Check", "Domain Intelligence", "Social Profile Discovery", "Reputation Scoring", "Deliverability Analysis", "Disposable Detection", "Batch Processing"]
+++

## Overview

Email Intelligence Hub is Prismatic's aggregated email analysis capability that combines data from multiple email intelligence sources into a unified investigation interface. Rather than querying individual services separately, the hub orchestrates parallel queries across verification providers, breach databases, reputation services, and social profile resolvers to produce a comprehensive email address assessment in a single API call.

The hub aggregates intelligence from multiple sources: [Have I Been Pwned](@/osint/haveibeenpwned.md) for breach exposure, EmailRep for reputation scoring and disposable detection, Hunter.io for email verification and domain enumeration, [Pipl](@/osint/pipl.md) for social profile resolution, and [Clearbit](@/osint/clearbit.md) for person and company enrichment. By correlating signals across these sources, the hub generates a unified confidence score that is more reliable than any single source.

For OSINT investigators, email addresses are often the most productive starting point for an investigation. A single email address can unlock the subject's full name, employer, social media profiles, breach history, and web activity. The Email Intelligence Hub automates this entire workflow, transforming a single data point into a comprehensive digital footprint within seconds. The hub also handles graceful degradation -- if one source is unavailable or rate-limited, it returns results from the remaining sources with appropriate confidence adjustments.

## Data Coverage

| Data Point | Description | Source(s) |
|-----------|-------------|-----------|
| **Email Verification** | Syntax, MX record, SMTP validation | Hunter, EmailRep |
| **Breach History** | Known data breach appearances with dates | HIBP, DeHashed |
| **Domain Intelligence** | Domain age, registration, MX config | Hunter, SecurityTrails |
| **Social Profiles** | Linked accounts across 200+ platforms | Pipl, FullContact |
| **Reputation Score** | Aggregate trust/[risk score](@/glossary/risk-score.md) (0-100) | EmailRep |
| **Deliverability** | Inbox placement probability | Hunter |
| **Disposable Detection** | Temporary/throwaway email identification | EmailRep |
| **Role Detection** | Personal vs. role-based (info@, admin@) | Hunter |
| **Person Enrichment** | Full name, title, employer, photo | Clearbit, Pipl |
| **Malicious Indicators** | Spam, phishing, malware history | EmailRep, Spamhaus |

### Multi-Source Fusion Model

```
Input: email@example.com
    |
    v
Parallel dispatch to all configured sources
    |
    +-- EmailRep: reputation score, disposable check, activity
    |
    +-- Hunter.io: verification, deliverability, domain data
    |
    +-- HIBP: breach exposure count and details
    |
    +-- Pipl: social profiles, personal identity
    |
    +-- Clearbit: person + company enrichment
    |
    v
Signal Fusion Engine: correlate, deduplicate, score
    |
    v
Unified Email Intelligence Report with confidence scores
```

## Integration with Prismatic

The Email Intelligence Hub provides the primary email investigation interface for the Prismatic platform, feeding into due diligence, fraud detection, and security assessment workflows.

```elixir
# Comprehensive email investigation
{:ok, intel} = EmailIntelligence.investigate("john.doe@example.com")
# => %{
#   email: "john.doe@example.com",
#   verification: %{
#     valid: true, deliverable: true, disposable: false,
#     role: false, free_provider: false,
#     mx_records: ["mail.example.com"]
#   },
#   reputation: %{
#     score: 72,
#     suspicious: false,
#     category: "professional",
#     first_seen: ~D[2018-03-15],
#     last_seen: ~D[2025-12-01],
#     credentials_leaked: true,
#     malicious_activity: false
#   },
#   breaches: [
#     %{name: "LinkedIn", date: ~D[2012-05-05], data_classes: ["email", "password"]},
#     %{name: "Dropbox", date: ~D[2012-07-01], data_classes: ["email", "password"]}
#   ],
#   person: %{
#     name: "John Doe",
#     title: "CTO",
#     company: "Example Corp",
#     location: "Prague, Czech Republic"
#   },
#   social_profiles: [
#     %{platform: "linkedin", url: "linkedin.com/in/johndoe"},
#     %{platform: "github", url: "github.com/johndoe"},
#     %{platform: "twitter", username: "@johndoe"}
#   ],
#   domain: %{
#     name: "example.com",
#     age_days: 3650,
#     registrar: "GoDaddy",
#     organization: "Example Corp"
#   },
#   confidence: 0.94,
#   sources_queried: [:emailrep, :hunter, :hibp, :pipl, :clearbit],
#   sources_responded: [:emailrep, :hunter, :hibp, :pipl, :clearbit]
# }

# Batch investigation for multiple addresses
{:ok, results} = EmailIntelligence.batch_investigate([
  "user1@example.com",
  "user2@example.com",
  "suspicious@tempmail.xyz"
], parallel: true)

# Domain-wide email enumeration
{:ok, emails} = EmailIntelligence.enumerate_domain("example.com",
  verify: true,
  enrich: true
)

# Quick reputation check (lightweight, fast)
{:ok, rep} = EmailIntelligence.quick_check("test@example.com")

# Check breach exposure only
{:ok, breaches} = EmailIntelligence.breach_check("user@example.com")
```

### Email Investigation Pipeline

```elixir
defmodule PrismaticIntelligence.Email.InvestigationPipeline do
  @moduledoc """
  Orchestrates comprehensive email investigation by aggregating
  intelligence from multiple sources with graceful degradation.
  """

  def investigate(email) do
    tasks = [
      Task.async(fn -> EmailRep.check(email) end),
      Task.async(fn -> HaveIBeenPwned.breaches(email) end),
      Task.async(fn -> Clearbit.enrich_person(email) end),
      Task.async(fn -> Pipl.search(email: email) end)
    ]

    results = Task.await_many(tasks, 15_000)
    [reputation, breaches, enrichment, identity] = results

    {:ok, %{
      email: email,
      reputation: extract_ok_or_nil(reputation),
      breaches: extract_ok_or_empty(breaches),
      person: extract_ok_or_nil(enrichment),
      identity: extract_ok_or_nil(identity),
      risk_assessment: assess_email_risk(reputation, breaches),
      confidence: calculate_confidence(results),
      investigated_at: DateTime.utc_now()
    }}
  end

  defp assess_email_risk(reputation, breaches) do
    rep_score = get_in_safe(reputation, [:score]) || 50
    breach_count = length(extract_ok_or_empty(breaches))

    cond do
      rep_score < 20 -> :high_risk
      breach_count > 5 and rep_score < 50 -> :elevated_risk
      breach_count > 0 -> :moderate_risk
      rep_score > 80 -> :low_risk
      true -> :unknown
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | Varies by underlying source |
| **Rate Limit** | Aggregated across sources; internally managed |
| **Data Format** | JSON (unified response format) |
| **Cost** | Mixed free and paid sources |
| **Caching** | Results cached for 24h to minimize API calls |
| **Fallback** | Graceful degradation if individual sources fail |

### Source Configuration
Each underlying source is independently configurable with API keys, rate limits, and enable/disable toggles. The hub automatically manages request distribution and fallback behavior.

## Use Cases

### Identity Verification
- Verify contact legitimacy during background investigations
- Resolve email addresses to full person profiles with employer context
- Cross-reference with [ARES](@/osint/ares.md) for Czech entity verification

### Fraud Detection
- Identify disposable/temporary email addresses in account registrations
- Detect email addresses associated with known malicious activity
- Flag high-risk emails based on reputation and breach exposure

### Breach Assessment
- Determine if a subject's credentials have been compromised
- Assess organizational breach exposure across all employee emails
- Feed breach data into [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md)s

## Related Sources

- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach database for exposure checks
- [Pipl](@/osint/pipl.md) - Deep people search and social profile resolution
- [Clearbit](@/osint/clearbit.md) - Person and company enrichment from email
- [Social Searcher](@/osint/social-searcher.md) - Social media monitoring for discovered profiles
- [LinkedIn Sales Navigator](@/osint/linkedin-sales.md) - Professional network context

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Email intelligence in security assessments
