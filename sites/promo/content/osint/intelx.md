+++
title = "Intelligence X"
weight = 45
[extra]
category = "global"
type = "search"
module = "IntelX"
description = "Search engine for leaked data, dark web, and historical content"
has_api = true
url = "https://intelx.io"
rate_limit = "API key required, tiered plans"
capabilities = ["Leak Search", "Dark Web Indexing", "Email Intelligence", "Domain Intelligence", "Paste Monitoring", "Historical Content"]
+++

## Overview

Intelligence X (IntelX) is a search engine and data archive that indexes content from the open web, dark web, paste sites, leaked databases, and other hard-to-reach sources. Unlike traditional search engines, IntelX specializes in preserving and making searchable data that is typically ephemeral or hidden. It is widely used by cybersecurity professionals, journalists, and investigators for uncovering compromised credentials, leaked documents, and threat actor communications.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Leaked Databases** | Credentials, personal data from breaches |
| **Dark Web Content** | .onion sites, forums, marketplaces |
| **Paste Sites** | Pastebin, Ghostbin, and similar platforms |
| **Public Documents** | Court records, government filings |
| **[WHOIS](@/glossary/whois.md) History** | Domain registration changes over time |
| **Social Media Archives** | Deleted or cached social media content |
| **Source Code** | GitHub, GitLab leaked repositories |

## Use Cases

### Breach Intelligence
- Search for compromised credentials by domain or email
- Identify exposure scope from data breaches
- Monitor for new leaks affecting your organization
- Track credential reuse patterns

### Dark Web Monitoring
- Monitor dark web forums for mentions of your brand
- Track threat actor communications and advertisements
- Identify stolen data being sold
- Discover planned attacks or campaigns

### Investigative Research
- Find deleted or hidden content
- Access historical versions of web pages
- Cross-reference identities across leaked datasets
- Build evidence chains for investigations

## Search Capabilities

```bash
# Search by email
email@example.com

# Search by domain
example.com

# Search by IP
192.168.1.1

# Search by Bitcoin address
1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa

# Search by phone number
+420123456789
```

## Integration

```elixir
# Search for email in leaks
{:ok, results} = IntelX.search("user@example.com", type: :email)

# Search domain across all sources
{:ok, findings} = IntelX.search("example.com", type: :domain)

# Get full result details
{:ok, details} = IntelX.fetch(result_id)

# Monitor for new mentions
{:ok, alert} = IntelX.monitor("example.com", callback: &notify/1)
```

## API Tiers

| Tier | Searches/Day | Results | Features |
|------|--------------|---------|----------|
| Free | 10 | Limited | Basic search |
| Professional | 5,000 | Full | API access, export |
| Enterprise | 50,000 | Full | Bulk search, monitoring |

## Related Sources

- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach notification and credential check
- [VirusTotal](/osint/virustotal/) - Malware and threat correlation
- [Hunter.io](/osint/hunter-io/) - Email discovery and verification
- [Wayback Machine](/osint/wayback-machine/) - Historical web content
- [Shodan](/osint/shodan/) - Infrastructure intelligence
