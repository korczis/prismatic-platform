+++
title = "PassiveTotal"
weight = 35
[extra]
category = "global"
type = "domain"
module = "Passivetotal"
description = "Passive DNS and threat infrastructure intelligence platform by RiskIQ (now Microsoft)"
has_api = true
url = "https://community.riskiq.com"
rate_limit = "15 req/min (community), custom (enterprise)"
capabilities = ["Passive DNS", "WHOIS History", "SSL Certificate Intelligence", "Host Pair Analysis", "Tracker Detection", "Component Analysis", "Malware Intelligence", "OSINT Enrichment"]
+++

## Overview

PassiveTotal, originally built by RiskIQ and now part of Microsoft Defender [Threat Intelligence](@/glossary/threat-intelligence.md) (MDTI), is a threat intelligence platform specializing in passive DNS resolution data, [WHOIS](@/glossary/whois.md) history, SSL certificate intelligence, and web component analysis. PassiveTotal excels at mapping Internet infrastructure relationships, making it the go-to tool for tracking threat actor infrastructure, identifying malicious campaigns, and understanding how domains, IPs, and certificates connect.

The platform collects passive DNS data from a global network of sensors, recording every DNS resolution observed without performing active queries. This creates a comprehensive historical record of which domains pointed to which IPs, enabling investigators to trace infrastructure changes, identify shared hosting, and discover related threat actor domains.

Within the Prismatic Platform, PassiveTotal provides historical DNS and infrastructure relationship intelligence for the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module and the [OSINT Core](@/apps/prismatic-osint-core.md) investigation framework.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Passive DNS** | Historical DNS resolutions from global sensor network |
| **WHOIS** | Current and historical WHOIS records with parsed fields |
| **SSL Certificates** | Certificate history with SHA-1 hash, issuer, SAN analysis |
| **Host Pairs** | Parent-child relationships between hosts (redirects, iframes) |
| **Trackers** | Google Analytics, Facebook Pixel, advertising network IDs |
| **Components** | Web technologies detected on hosts (CMS, frameworks, etc.) |
| **Malware** | Malware hash associations with domains and IPs |
| **OSINT** | Aggregated threat intelligence from public sources |
| **Projects** | Collaborative investigation workspace |

### Host Pair Analysis

PassiveTotal's unique host pair feature discovers relationships between domains:
```
example-phishing.com (child)
  -> Redirects to: legitimate-bank.com (parent)
  -> Iframe loads: evil-capture.com (child)
  -> JS includes: cdn-tracking.com (child)
```

## Integration with Prismatic

PassiveTotal provides infrastructure relationship intelligence for the Prismatic Platform, enabling deep threat infrastructure analysis.

```elixir
# Get passive DNS resolutions for a domain
{:ok, pdns} = PassiveTotal.passive_dns("example.com")
# => %{
#   results: [
#     %{resolve: "93.184.216.34", resolve_type: "ip",
#       first_seen: "2020-01-15", last_seen: "2024-12-01",
#       source: ["riskiq", "pingly"]},
#     %{resolve: "104.21.45.67", resolve_type: "ip",
#       first_seen: "2019-03-10", last_seen: "2020-01-14",
#       source: ["riskiq"]}
#   ]
# }

# Reverse passive DNS (which domains pointed to an IP)
{:ok, reverse} = PassiveTotal.passive_dns("93.184.216.34", direction: :reverse)

# Get WHOIS information
{:ok, whois} = PassiveTotal.whois("example.com")

# Search WHOIS by field (find domains by registrant email)
{:ok, related} = PassiveTotal.whois_search(email: "admin@example.com")

# Get SSL certificate history
{:ok, certs} = PassiveTotal.ssl_certificates("example.com")

# Search by SSL certificate hash
{:ok, hosts} = PassiveTotal.ssl_search(sha1: "abc123...")

# Get host pairs (parent/child relationships)
{:ok, pairs} = PassiveTotal.host_pairs("example.com", direction: :children)

# Get web components on a host
{:ok, components} = PassiveTotal.components("example.com")

# Get tracking codes associated with a host
{:ok, trackers} = PassiveTotal.trackers("example.com")

# Search by tracker ID (find all sites with same Google Analytics ID)
{:ok, sites} = PassiveTotal.tracker_search(type: "GoogleAnalyticsAccountNumber",
                                            value: "UA-12345678")
```

### Threat Infrastructure Tracking Pipeline

```elixir
defmodule PrismaticOsint.ThreatIntel.InfrastructureTracker do
  @moduledoc """
  Tracks threat actor infrastructure using PassiveTotal's passive DNS,
  WHOIS, and host pair analysis combined with SecurityTrails history.
  """

  def track_infrastructure(seed_domain) do
    with {:ok, pdns} <- PassiveTotal.passive_dns(seed_domain),
         {:ok, whois} <- PassiveTotal.whois(seed_domain),
         {:ok, related} <- find_related_domains(whois),
         {:ok, pairs} <- PassiveTotal.host_pairs(seed_domain, direction: :children),
         {:ok, trackers} <- expand_via_trackers(seed_domain) do
      {:ok, %{
        seed: seed_domain,
        ip_history: pdns.results,
        registration: whois,
        related_domains: related,
        host_relationships: pairs,
        tracker_linked_sites: trackers,
        infrastructure_map: build_infrastructure_graph(pdns, related, pairs),
        timeline: build_infrastructure_timeline(pdns, whois)
      }}
    end
  end

  defp find_related_domains(whois) do
    PassiveTotal.whois_search(email: whois.registrant_email)
  end
end
```

## Rate Limits and Access

| Tier | Requests/Min | Features |
|------|-------------|----------|
| **Community** | 15 | Passive DNS, WHOIS, components |
| **Enterprise** | Custom | Full API, bulk, projects, integrations |

### Authentication
Username and API key via HTTP Basic Auth. Free community tier available with registration at community.riskiq.com.

## Use Cases

### Threat Infrastructure Analysis
- Track threat actor domains through passive DNS pivoting
- Discover related infrastructure via shared WHOIS registrants
- Map C2 infrastructure using host pair and tracker analysis

### Attack Surface Discovery
- Discover shadow IT through passive DNS correlation
- Identify all domains sharing infrastructure with target organization
- Feed infrastructure relationships into [Perimeter](@/apps/prismatic-perimeter.md) EASM

### Brand Protection
- Discover phishing sites via host pair analysis (redirects to legitimate sites)
- Track shared tracking codes across legitimate and fraudulent sites
- Correlate with [SecurityTrails](@/osint/securitytrails.md) for historical DNS context

## Related Sources

- [SecurityTrails](@/osint/securitytrails.md) - Historical DNS and WHOIS intelligence
- [DNSDumpster](@/osint/dnsdumpster.md) - DNS reconnaissance and mapping
- [crt.sh](@/osint/crtsh.md) - [Certificate Transparency](@/glossary/certificate-transparency.md) for domain discovery
- [Censys](@/osint/censys.md) - Internet scanning with certificate intelligence
- [ONYPHE](@/osint/onyphe.md) - European cyber defense with passive DNS
- [BuiltWith](@/osint/builtwith.md) - Technology profiling for component correlation
