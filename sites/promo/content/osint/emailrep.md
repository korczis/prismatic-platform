+++
title = "EmailRep"
weight = 27
[extra]
category = "global"
type = "email"
module = "EmailRep"
description = "Email reputation and risk scoring API for fraud prevention and email intelligence"
has_api = true
url = "https://emailrep.io"
rate_limit = "No published limit (free), custom (enterprise)"
capabilities = ["Email Reputation Scoring", "Breach Detection", "Social Profile Discovery", "Domain Analysis", "Disposable Email Detection", "Email Age Estimation", "Fraud Risk Assessment", "Dark Web Presence"]
+++

## Overview

EmailRep (also known as Sublime Security's email reputation API) provides comprehensive reputation intelligence for any email address. It aggregates data from over 100 sources -- including social media profiles, breach databases, domain registrars, and dark web monitoring -- to produce a [risk score](@/glossary/risk-score.md) and detailed profile for every queried email address.

The API returns not just a score but a rich set of boolean signals: Has this email appeared in breaches? Does it have associated social profiles? Is it a disposable address? Has it been spotted on the dark web? This granularity makes EmailRep a powerful tool for fraud prevention, phishing detection, and identity verification workflows.

Within the Prismatic Platform, EmailRep serves as the email reputation scoring engine, feeding risk signals into the [OSINT Core](@/apps/prismatic-osint-core.md) investigation pipeline and the [HAWKEYE](@/apps/prismatic-hawkeye.md) visitor intelligence system.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Reputation Score** | none / low / medium / high reputation classification |
| **Suspicious Flag** | Boolean indicator of suspicious activity patterns |
| **Breach Count** | Number of known data breaches containing this email |
| **Social Profiles** | Detected profiles (LinkedIn, Facebook, Twitter, GitHub, etc.) |
| **Domain Analysis** | Domain age, free provider detection, disposable detection |
| **Dark Web Presence** | Whether the email appears in dark web datasets |
| **Malicious Activity** | Association with spam, phishing, or malware campaigns |
| **Email Age** | Estimated age of the email address based on first-seen data |
| **Deliverability** | SMTP validation and MX record verification |
| **Profile Links** | Direct URLs to discovered social media profiles |

### Reputation Classification

| Level | Meaning |
|-------|---------|
| **high** | Long-established email with social presence and no breach history |
| **medium** | Some social presence but limited history or minor flags |
| **low** | Limited social presence, recent creation, or breach exposure |
| **none** | No data available, brand new, or disposable email |

## Integration with Prismatic

EmailRep feeds into the Prismatic email intelligence pipeline, providing reputation context for emails discovered by [Hunter.io](@/osint/hunter.md) and breach-exposed emails from [Have I Been Pwned](@/osint/haveibeenpwned.md).

```elixir
# Get email reputation
{:ok, rep} = EmailRep.query("user@example.com")
# => %{
#   email: "user@example.com",
#   reputation: "high",
#   suspicious: false,
#   references: 15,
#   details: %{
#     blacklisted: false,
#     malicious_activity: false,
#     malicious_activity_recent: false,
#     credentials_leaked: true,
#     credentials_leaked_recent: false,
#     data_breach: true,
#     first_seen: "2015-03-12",
#     last_seen: "2024-11-30",
#     domain_exists: true,
#     domain_reputation: "high",
#     new_domain: false,
#     days_since_domain_creation: 9125,
#     suspicious_tld: false,
#     spam: false,
#     free_provider: false,
#     disposable: false,
#     deliverable: true,
#     accept_all: false,
#     valid_mx: true,
#     primary_mx: "mx1.example.com",
#     spoofable: false,
#     spf_strict: true,
#     dmarc_enforced: true,
#     profiles: ["linkedin", "github", "twitter"]
#   }
# }

# Report a malicious email (contribute to the database)
{:ok, _} = EmailRep.report("phishing@malicious.com",
  tags: ["phishing", "bec"],
  description: "Business email compromise attempt impersonating CEO"
)

# Bulk reputation check
{:ok, results} = EmailRep.bulk_query(["user1@example.com", "user2@example.com"])
```

### Email Risk Scoring Pipeline

```elixir
defmodule PrismaticOsint.Enrichment.EmailRiskScorer do
  @moduledoc """
  Combines EmailRep reputation with Hunter.io discovery and HIBP breach
  data for comprehensive email risk scoring.
  """

  def score_email(email) do
    with {:ok, rep} <- EmailRep.query(email),
         {:ok, breaches} <- Hibp.check_email(email) do
      risk_factors = [
        {:reputation, reputation_risk(rep.reputation)},
        {:breach_exposure, breach_risk(breaches)},
        {:disposable, if(rep.details.disposable, do: 30, else: 0)},
        {:dark_web, if(rep.details.malicious_activity, do: 25, else: 0)},
        {:email_security, email_security_risk(rep.details)},
        {:social_presence, social_risk(rep.details.profiles)}
      ]

      {:ok, %{
        email: email,
        risk_score: calculate_composite_risk(risk_factors),
        risk_factors: risk_factors,
        reputation: rep.reputation,
        breach_count: length(breaches),
        social_profiles: rep.details.profiles,
        recommendation: generate_recommendation(risk_factors)
      }}
    end
  end
end
```

## Rate Limits and Access

| Tier | Features |
|------|----------|
| **Free** | Basic reputation query, no rate limit published |
| **Pro** | Bulk queries, reporting API, priority access |
| **Enterprise** | Custom integration, SLA, dedicated support |

### Authentication
API key passed via `Key` header. Free tier available with registration. Enterprise keys unlock reporting and bulk capabilities.

## Use Cases

### Fraud Prevention
- Score incoming registration emails for fraud risk
- Detect disposable and temporary email addresses
- Identify emails associated with known malicious campaigns

### Phishing Detection
- Validate sender reputation in email security workflows
- Detect spoofed or impersonated email addresses
- Feed reputation data into the [HAWKEYE](@/apps/prismatic-hawkeye.md) threat assessment

### Identity Verification
- Verify email legitimacy for KYC/AML processes
- Cross-reference with [FullContact](@/osint/fullcontact.md) person enrichment
- Assess social media presence for identity validation

## Related Sources

- [Hunter.io](@/osint/hunter.md) - Email discovery for reputation assessment
- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach exposure correlation
- [FullContact](@/osint/fullcontact.md) - Person enrichment from email addresses
- [DeHashed](@/osint/dehashed.md) - Credential exposure details for flagged emails
- [IPQualityScore](@/osint/ipqualityscore.md) - Fraud scoring with email reputation integration
