+++
title = "PhishTank"
weight = 36
[extra]
category = "global"
type = "threat"
module = "Phishtank"
description = "Community-driven phishing URL verification and intelligence database operated by Cisco Talos"
has_api = true
url = "https://phishtank.org"
rate_limit = "Varies by API key; database download unlimited"
capabilities = ["Phishing URL Check", "URL Submission", "Community Verification", "Phishing Database Download", "Domain Analysis", "Target Brand Identification", "Trend Analysis"]
+++

## Overview

PhishTank, operated by Cisco Talos (formerly OpenDNS), is the world's largest community-driven phishing verification platform. Users submit suspected phishing URLs which are then verified by the community through a voting process. Once a URL is confirmed as phishing, it enters the verified phishing database -- a continuously updated feed of confirmed phishing sites that is used by browsers, email security gateways, and security tools worldwide.

PhishTank's community model has verified millions of phishing URLs since its launch in 2006, providing one of the most reliable sources of confirmed phishing intelligence. The platform identifies not just the phishing URL but also the target brand being impersonated, enabling organizations to monitor phishing campaigns targeting their brand.

Within the Prismatic Platform, PhishTank provides phishing intelligence for the [OSINT Core](@/apps/prismatic-osint-core.md) URL analysis pipeline and feeds into the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md) engine.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Phishing URLs** | Millions of verified phishing URLs |
| **Verification Status** | Community-verified, pending, or invalid |
| **Target Brand** | Organization being impersonated (banks, tech, etc.) |
| **Submission Date** | When the URL was first reported |
| **Verification Date** | When community reached consensus |
| **Online Status** | Whether the phishing page is still active |
| **Vote Count** | Number of community votes (valid/invalid) |
| **Submitter** | Anonymous submitter identification |

### Verification Process

```
URL Submitted -> Community Votes -> Threshold Reached -> VERIFIED PHISH
                                 -> Not Phishing -> Marked Invalid
                                 -> Insufficient Votes -> Pending
```

## Integration with Prismatic

PhishTank feeds phishing intelligence into the Prismatic URL analysis and brand protection pipelines.

```elixir
# Check if a URL is in the PhishTank database
{:ok, result} = PhishTank.check_url("https://suspicious-bank-login.com/verify")
# => %{
#   in_database: true,
#   phish_id: 8234567,
#   url: "https://suspicious-bank-login.com/verify",
#   verified: true,
#   verified_at: ~U[2024-03-15 14:30:00Z],
#   valid: true,
#   online: true,
#   target: "Chase Bank",
#   submission_time: ~U[2024-03-15 12:00:00Z],
#   details_url: "https://phishtank.org/phish_detail.php?phish_id=8234567"
# }

# Submit a suspected phishing URL
{:ok, submission} = PhishTank.submit_url("https://new-phishing-site.com/login",
  phish_detail_url: "https://legitimate-bank.com"
)

# Download the complete verified phishing database
{:ok, database} = PhishTank.download_database(format: :json)
# => %{count: 75_000, entries: [...]}

# Search for phishing targeting a specific brand
{:ok, brand_phish} = PhishTank.search(target: "PayPal", online: true)

# Get recent phishing submissions
{:ok, recent} = PhishTank.recent(limit: 100)
```

### Brand Protection Pipeline

```elixir
defmodule PrismaticPerimeter.BrandProtection.PhishingMonitor do
  @moduledoc """
  Monitors for phishing campaigns targeting protected brands
  using PhishTank, URLScan, and IPQualityScore.
  """

  def monitor_brand(brand_name, brand_domains) do
    with {:ok, phishtank} <- PhishTank.search(target: brand_name, online: true),
         {:ok, urlscan} <- search_urlscan(brand_domains),
         {:ok, ct_domains} <- discover_lookalike_domains(brand_domains) do
      {:ok, %{
        brand: brand_name,
        active_phishing_urls: phishtank,
        suspicious_urls: urlscan,
        lookalike_domains: ct_domains,
        total_active_threats: count_active(phishtank, urlscan),
        recommendations: generate_takedown_recommendations(phishtank)
      }}
    end
  end
end
```

## Rate Limits and Access

| Access Method | Rate Limit | Features |
|--------------|-----------|----------|
| **Web Interface** | Unlimited | URL check, submit, browse |
| **API (Free)** | Varies | URL lookup, recent phishing |
| **Database Download** | Once per 30 min | Full verified database (JSON/CSV) |
| **Developer API** | Higher limits | All features, bulk operations |

### Authentication
API key required via URL parameter for API access. Free registration provides API key.

### Database Download
The complete verified phishing database is available for download in JSON, CSV, and XML formats, updated every 30 minutes.

## Use Cases

### Phishing Detection
- Real-time URL checking against verified phishing database
- Integrate into email security gateways and web proxies
- Cross-reference with [URLScan](@/osint/urlscan.md) for visual verification

### Brand Protection
- Monitor for phishing campaigns targeting your organization
- Track phishing trends and identify prolific campaigns
- Feed brand [threat intelligence](@/glossary/threat-intelligence.md) into [Perimeter](@/apps/prismatic-perimeter.md) security ratings

### Threat Intelligence
- Correlate phishing URLs with [IPQualityScore](@/osint/ipqualityscore.md) fraud scoring
- Map phishing infrastructure using [SecurityTrails](@/osint/securitytrails.md) DNS data
- Feed confirmed phishing IOCs into [AlienVault OTX](@/osint/alienvault-otx.md) pulses

## Related Sources

- [URLScan](@/osint/urlscan.md) - URL analysis with screenshot and DOM capture
- [IPQualityScore](@/osint/ipqualityscore.md) - URL phishing and fraud scoring
- [VirusTotal](@/osint/virustotal.md) - Multi-engine URL scanning
- [AlienVault OTX](@/osint/alienvault-otx.md) - Community threat intelligence sharing
- [Spamhaus](@/osint/spamhaus.md) - Domain blocklists for phishing infrastructure
