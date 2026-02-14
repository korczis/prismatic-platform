+++
title = "Have I Been Pwned"
weight = 12
[extra]
category = "global"
type = "breach"
module = "Hibp"
description = "Comprehensive breach detection service tracking billions of compromised accounts"
has_api = true
url = "https://haveibeenpwned.com"
rate_limit = "10 req/min (API key required for email search)"
capabilities = ["Breach Search", "Password Exposure Check", "Domain Search", "Paste Monitoring", "Breach Notification", "Data Class Analysis"]
+++

## Overview

Have I Been Pwned (HIBP), created by security researcher Troy Hunt, is the world's largest aggregator of data breach information. The service tracks billions of compromised accounts across thousands of data breaches, allowing individuals and organizations to check whether their email addresses, passwords, or domains have appeared in known breaches.

HIBP is an essential component of any due diligence, compliance, or security posture assessment workflow. It provides critical insight into credential exposure that directly impacts organizational risk.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Breached Accounts** | 13+ billion compromised accounts indexed |
| **Breach Sources** | 700+ distinct breach events cataloged |
| **Data Classes** | Email, password, name, phone, address, IP, etc. |
| **Pastes** | Compromised data found on paste sites |
| **Passwords** | 800M+ unique passwords from breaches (k-anonymity) |
| **Domain Exposure** | All breached accounts for a given domain |

### Breach Intelligence

Each indexed breach includes rich metadata:
- Breach date and discovery date
- Affected account count
- Compromised data classes
- Verification status
- Sensitivity flag (spam lists vs. adult sites)

## Integration with Prismatic

HIBP integrates with the Prismatic platform for automated breach exposure monitoring, compliance assessments, and [security rating](@/glossary/security-rating.md) calculations.

```elixir
# Check if an email appears in any breach
{:ok, breaches} = Hibp.check_email("user@example.com")
# => [
#   %{name: "Adobe", breach_date: ~D[2013-10-04], data_classes: ["emails", "passwords"]},
#   %{name: "LinkedIn", breach_date: ~D[2012-05-05], data_classes: ["emails", "passwords"]}
# ]

# Check if a password has been exposed (uses k-anonymity - password never sent)
{:ok, exposure} = Hibp.check_password("hunter2")
# => %{exposed: true, count: 17_043}

# Get all breaches for a domain
{:ok, domain_breaches} = Hibp.domain_search("example.com")
# => %{
#   breaches: [...],
#   total_exposed_accounts: 247,
#   unique_breaches: 5,
#   data_classes_exposed: ["emails", "passwords", "names", "phone_numbers"]
# }

# Get breach details
{:ok, breach} = Hibp.get_breach("Adobe")

# List all breaches in the database
{:ok, all_breaches} = Hibp.list_breaches()

# Check for pastes containing an email
{:ok, pastes} = Hibp.check_pastes("user@example.com")
```

### Compliance and Due Diligence Pipeline

HIBP data feeds directly into the [Prismatic Compliance](/apps/prismatic-compliance/) and [Prismatic Perimeter](/apps/prismatic-perimeter/) modules for security posture assessment.

```elixir
defmodule PrismaticPerimeter.Assessment.BreachExposure do
  @moduledoc """
  Assesses organization breach exposure for security ratings.
  """

  def assess_domain(domain) do
    with {:ok, breaches} <- Hibp.domain_search(domain),
         {:ok, score} <- calculate_breach_risk_score(breaches) do
      {:ok, %{
        domain: domain,
        risk_score: score,
        total_exposed: breaches.total_exposed_accounts,
        breach_count: breaches.unique_breaches,
        most_recent: most_recent_breach(breaches),
        recommendation: generate_recommendation(score)
      }}
    end
  end

  defp calculate_breach_risk_score(breaches) do
    # Higher exposure = lower security rating
    base_score = 100 - min(breaches.total_exposed_accounts / 10, 60)
    recency_penalty = recency_factor(breaches)
    {:ok, max(base_score - recency_penalty, 0)}
  end
end
```

## Rate Limits and Access

| Tier | Rate Limit | Features |
|------|-----------|----------|
| **Password API** | No limit | k-anonymity password check (free, no key) |
| **Breach API** | 10 req/min | Email breach lookup (API key required) |
| **Domain Search** | 10 req/min | Domain-level breach data (subscription) |
| **Enterprise** | Custom | Bulk operations, webhook notifications |

### Authentication
The breach search API requires a paid API key. The Pwned Passwords API (k-anonymity model) is free and does not require authentication.

### Privacy Model
The Pwned Passwords API uses k-anonymity: only the first 5 characters of the SHA-1 hash are sent to the API, which returns all matching suffixes. The full hash never leaves the client.

## Use Cases

### Security Posture Assessment
- Measure organizational breach exposure for [security ratings](/apps/prismatic-perimeter/)
- Track breach exposure trends over time
- Compare exposure against industry benchmarks

### Compliance
- [GDPR](@/glossary/gdpr.md) breach notification requirement support
- [NIS2](/apps/prismatic-compliance/) security measure validation
- SOC 2 credential management evidence

### Due Diligence
- Pre-acquisition target breach exposure assessment
- Vendor and third-party risk evaluation
- Executive exposure monitoring

## Related Sources

- [VirusTotal](/osint/virustotal/) - Malware and URL scanning for breach vector analysis
- [Shodan](/osint/shodan/) - Identify exposed services that may lead to breaches
- [URLScan](/osint/urlscan/) - Detect phishing pages targeting breached users
- [EU Sanctions](/osint/eu-sanctions/) - Cross-reference breached entities against sanctions lists
- [OFAC](/osint/ofac/) - SDN list cross-referencing for due diligence
