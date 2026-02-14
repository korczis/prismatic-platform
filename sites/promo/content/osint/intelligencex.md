+++
title = "Intelligence X"
weight = 29
[extra]
category = "global"
type = "breach"
module = "IntelligenceX"
description = "Search engine and archive for leaked data, dark web content, and historical web snapshots"
has_api = true
url = "https://intelx.io"
rate_limit = "10 req/day (free), 10000 req/day (professional), unlimited (enterprise)"
capabilities = ["Leak Search", "Dark Web Archive", "Paste Search", "Domain Intelligence", "Email Search", "Phone Search", "Bitcoin Address Search", "IBAN Search", "Historical Data", "Phonebook API"]
+++

## Overview

Intelligence X is a unique search engine and data archive that preserves and indexes content from the dark web, data leaks, paste sites, and other hard-to-reach sources that are typically ephemeral. Founded in Prague, Czech Republic, Intelligence X operates one of the most comprehensive archives of leaked data, dark web marketplace content, and historically significant datasets.

Unlike conventional search engines, Intelligence X indexes content that other platforms deliberately exclude: leaked databases, dark web forums, ransomware gang leak sites, paste dumps, and government document leaks. The platform maintains historical snapshots, meaning that even after content is removed from its original source, Intelligence X preserves it for legitimate investigation purposes.

Within the Prismatic Platform, Intelligence X serves as the deep intelligence layer for the [OSINT Core](@/apps/prismatic-osint-core.md) investigation framework, providing access to dark web and leak data that surface-level tools cannot reach.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Data Leaks** | Indexed content from major data breaches and leaks |
| **Dark Web** | Archived Tor hidden service content (marketplaces, forums) |
| **Paste Sites** | Pastebin, Ghostbin, and other paste platform content |
| **Public Records** | Government documents, court records, regulatory filings |
| **[Whois](@/glossary/whois.md) History** | Historical WHOIS records for domains |
| **DNS Records** | Current and historical DNS configurations |
| **Cryptocurrency** | Bitcoin and other cryptocurrency address tracking |
| **Email Intelligence** | Email appearances across indexed sources |
| **Phone Intelligence** | Phone number appearances in leaked datasets |
| **IBAN/Financial** | Banking identifiers in leaked financial data |

### Archive Persistence

Intelligence X archives data with immutable timestamps:
- Dark web content preserved even after takedown
- Paste content archived before deletion
- Leak data indexed with provenance metadata
- Historical web snapshots for investigation timelines

## Integration with Prismatic

Intelligence X provides deep intelligence capabilities for the Prismatic investigation pipeline, complementing surface-level breach tools like [Have I Been Pwned](@/osint/haveibeenpwned.md) and [DeHashed](@/osint/dehashed.md).

```elixir
# Search for any term across all indexed sources
{:ok, results} = IntelligenceX.search("example.com")
# => %{
#   id: "search_id_abc123",
#   status: 0,
#   records: [
#     %{type: "dataleak", name: "example_com_leak_2023.sql",
#       date: ~U[2023-06-15 00:00:00Z], bucket: "leaks",
#       media: 24, size: 15_000_000},
#     %{type: "paste", name: "Pastebin paste abc123",
#       date: ~U[2024-01-20 14:30:00Z], bucket: "pastes"},
#     %{type: "darknet", name: "Ransomware Blog Post - Example Corp",
#       date: ~U[2024-03-05 00:00:00Z], bucket: "darknet"}
#   ]
# }

# Search specifically for an email
{:ok, results} = IntelligenceX.search("user@example.com", type: :email)

# Search for cryptocurrency address
{:ok, results} = IntelligenceX.search("bc1qxy2kgdygjrsqtzq2n0yrf...", type: :bitcoin)

# Search phone number
{:ok, results} = IntelligenceX.search("+420123456789", type: :phone)

# Phonebook API (discover subdomains, emails, URLs)
{:ok, phonebook} = IntelligenceX.phonebook("example.com", target: :domain)
# => %{selectors: ["www.example.com", "api.example.com", "staging.example.com"]}

{:ok, emails} = IntelligenceX.phonebook("example.com", target: :email)
# => %{selectors: ["admin@example.com", "info@example.com"]}

# Get file preview from search result
{:ok, preview} = IntelligenceX.get_preview(result_id, storage_id)

# Get search statistics
{:ok, stats} = IntelligenceX.stats()
```

### Deep Investigation Pipeline

```elixir
defmodule PrismaticOsint.Investigation.DeepIntelligence do
  @moduledoc """
  Deep intelligence gathering using Intelligence X's dark web
  and leak archives combined with surface-level OSINT sources.
  """

  def deep_investigate(target) do
    with {:ok, intelx} <- IntelligenceX.search(target),
         {:ok, dehashed} <- DeHashed.search(email: target),
         {:ok, hibp} <- Hibp.check_email(target),
         {:ok, phonebook} <- IntelligenceX.phonebook(target, target: :email) do
      {:ok, %{
        target: target,
        surface_exposure: %{
          hibp_breaches: length(hibp),
          dehashed_records: dehashed.total
        },
        deep_exposure: %{
          leak_mentions: count_by_type(intelx.records, "dataleak"),
          dark_web_mentions: count_by_type(intelx.records, "darknet"),
          paste_mentions: count_by_type(intelx.records, "paste")
        },
        associated_emails: phonebook.selectors,
        timeline: build_exposure_timeline(intelx.records),
        risk_level: assess_deep_risk(intelx, dehashed, hibp)
      }}
    end
  end
end
```

## Rate Limits and Access

| Tier | Searches/Day | Features |
|------|-------------|----------|
| **Free** | 10 | Basic search, limited results |
| **Professional** | 10,000 | Full search, phonebook, statistics |
| **Enterprise** | Unlimited | Real-time API, bulk exports, custom retention |

### Authentication
API key required via `x-key` header. Free tier provides limited access. Professional and enterprise tiers unlock full capabilities.

### Legal and Ethical Considerations
Intelligence X data includes sensitive leaked information. Usage must comply with applicable data protection laws. Access is provided for legitimate security research, journalism, and law enforcement purposes.

## Use Cases

### Corporate Threat Assessment
- Discover if organizational data has appeared on dark web leak sites
- Monitor ransomware gang blogs for mentions of client organizations
- Feed deep intelligence into [Perimeter](@/apps/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md)s

### Investigation and Attribution
- Trace cryptocurrency transactions associated with threat actors
- Search dark web forums for mentions of specific targets or campaigns
- Cross-reference with [OFAC](@/osint/ofac.md) and [EU Sanctions](@/osint/eu-sanctions.md) for sanctioned entity investigations

### Data Breach Response
- Determine the scope and content of leaked data after a breach
- Identify where leaked data has been redistributed
- Correlate with [DeHashed](@/osint/dehashed.md) and [Have I Been Pwned](@/osint/haveibeenpwned.md) for comprehensive exposure assessment

## Related Sources

- [DeHashed](@/osint/dehashed.md) - Credential exposure from breach databases
- [Have I Been Pwned](@/osint/haveibeenpwned.md) - Breach notification and domain exposure
- [Hunter.io](@/osint/hunter.md) - Email discovery for exposure monitoring scope
- [VirusTotal](@/osint/virustotal.md) - Malware analysis for leaked file verification
- [OFAC](@/osint/ofac.md) - Sanctions list cross-referencing for financial investigations
- [EU Sanctions](@/osint/eu-sanctions.md) - EU restrictive measures for compliance checks
