+++
title = "GreyNoise"
weight = 13
[extra]
category = "global"
type = "ip"
module = "GreyNoise"
description = "Internet noise analysis platform distinguishing targeted attacks from background scanning"
has_api = true
url = "https://www.greynoise.io"
rate_limit = "50 req/day (community), 5000 req/day (paid)"
capabilities = ["IP Context", "Noise Classification", "RIOT Dataset", "Mass Scanner Detection", "Tag-Based Search", "CVE Exploitation Tracking"]
+++

## Overview

GreyNoise collects, analyzes, and labels data on IPs that scan and attack the Internet. It operates a global network of passive sensors (honeypots) that observe unsolicited Internet traffic, distinguishing between background noise (mass scanners, search engines, worms) and targeted attacks.

This distinction is critical for security operations: when a SOC analyst sees an IP in their logs, GreyNoise answers the question "Is this IP scanning the entire Internet, or specifically targeting me?" This dramatically reduces alert fatigue and helps focus investigation on genuine threats.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Noise Classification** | Mass scanner, benign service, malicious, unknown |
| **RIOT (Rule It Out)** | Known benign services (CDNs, DNS, SaaS) |
| **Tags** | Behavioral tags (e.g., "Mirai", "SSH Bruteforcer", "Struts Scanner") |
| **[CVE](@/glossary/cve.md) Tracking** | IPs actively exploiting specific CVEs |
| **Metadata** | ASN, organization, OS, ports, protocols |
| **Timeline** | First/last seen timestamps, activity patterns |
| **Sensor Coverage** | Global honeypot network visibility |

### Classification Model

GreyNoise classifies every observed IP into one of these categories:

| Classification | Meaning |
|---------------|---------|
| **benign** | Known legitimate scanner ([Shodan](@/glossary/shodan.md), [Censys](@/glossary/censys.md), search engines) |
| **malicious** | Actively attacking (exploiting vulnerabilities, brute forcing) |
| **unknown** | Scanning but intent unclear |
| **RIOT** | Known benign service IP (not a scanner) |

## Integration with Prismatic

GreyNoise is integrated into the Prismatic [threat intelligence](@/glossary/threat-intelligence.md) pipeline, feeding into both the [HAWKEYE](/apps/prismatic-hawkeye/) visitor intelligence system and the [Prismatic Perimeter](/apps/prismatic-perimeter/) [security rating](@/glossary/security-rating.md) engine.

```elixir
# Quick IP classification
{:ok, classification} = GreyNoise.quick("1.2.3.4")
# => %{
#   ip: "1.2.3.4",
#   noise: true,
#   riot: false,
#   classification: "malicious",
#   name: "unknown",
#   link: "https://viz.greynoise.io/ip/1.2.3.4"
# }

# Full IP context with tags and metadata
{:ok, context} = GreyNoise.context("1.2.3.4")
# => %{
#   ip: "1.2.3.4",
#   seen: true,
#   classification: "malicious",
#   tags: ["Mirai", "SSH Bruteforcer"],
#   first_seen: "2024-01-15",
#   last_seen: "2024-03-20",
#   metadata: %{asn: "AS4134", city: "Beijing", country: "China", os: "Linux"},
#   cve: ["CVE-2021-44228"]
# }

# Check RIOT dataset (known benign services)
{:ok, riot} = GreyNoise.riot("8.8.8.8")
# => %{ip: "8.8.8.8", riot: true, name: "Google DNS", category: "dns"}

# Search by tag
{:ok, results} = GreyNoise.search("tags:\"Mirai\" classification:malicious last_seen:1w")

# Get IPs exploiting a specific CVE
{:ok, exploiters} = GreyNoise.search("cve:CVE-2021-44228")

# Bulk IP lookup
{:ok, bulk} = GreyNoise.multi(["1.2.3.4", "5.6.7.8", "9.10.11.12"])
```

### Alert Triage Pipeline

```elixir
defmodule PrismaticPerimeter.Triage.NoiseFilter do
  @moduledoc """
  Filters security alerts using GreyNoise to remove background noise.
  Reduces false positives by 60-80% in typical environments.
  """

  def triage_alert(alert) do
    with {:ok, context} <- GreyNoise.context(alert.source_ip) do
      case context.classification do
        "benign" ->
          {:ok, :suppress, "Known benign scanner: #{context.name}"}

        "malicious" when context.noise == true ->
          {:ok, :lower_priority, "Mass scanner, not targeted"}

        "malicious" when context.noise == false ->
          {:ok, :escalate, "Targeted attack from known malicious IP"}

        _ ->
          {:ok, :investigate, "Unknown classification, manual review needed"}
      end
    end
  end
end
```

## Rate Limits and Access

| Tier | Queries/Day | Features |
|------|------------|----------|
| **Community** | 50 | Quick/RIOT lookup only |
| **Starter** | 5,000 | Full context, tags, GNQL search |
| **Business** | 25,000 | Bulk API, integrations, alerts |
| **Enterprise** | Unlimited | Real-time feed, custom sensors |

### Authentication
API key required for all tiers. Community tier available with free registration.

## Use Cases

### SOC Alert Reduction
- Filter background noise from security alerts
- Reduce false positive investigation time by 60-80%
- Focus analyst attention on genuinely targeted attacks

### Threat Intelligence
- Track mass exploitation campaigns (Log4Shell, MOVEit, etc.)
- Identify scanning infrastructure operated by threat actors
- Correlate with [AbuseIPDB](/osint/abuseipdb/) for abuse context

### Attack Surface Monitoring
- Identify which scanners are probing your infrastructure
- Distinguish [Shodan](/osint/shodan/)/[Censys](/osint/censys/) scans from malicious reconnaissance
- Feed intelligence into [Perimeter](/apps/prismatic-perimeter/) security ratings

## Related Sources

- [AbuseIPDB](/osint/abuseipdb/) - Community-driven IP abuse reporting
- [Shodan](/osint/shodan/) - Internet device search and port scanning
- [Censys](/osint/censys/) - Internet-wide scanning and certificate intelligence
- [VirusTotal](/osint/virustotal/) - Multi-engine threat analysis
- [URLScan](/osint/urlscan/) - URL-level threat analysis
