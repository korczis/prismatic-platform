+++
title = "Spamhaus"
weight = 39
[extra]
category = "global"
type = "ip"
module = "Spamhaus"
description = "World's leading IP and domain blocklist provider for spam, malware, and botnet protection"
has_api = true
url = "https://www.spamhaus.org"
rate_limit = "DNSBL: 300k queries/day (free); Data Query Service: plan-dependent"
capabilities = ["IP Blocklists (SBL/XBL/PBL)", "Domain Blocklists (DBL)", "Botnet C2 Detection", "Malware Distribution Tracking", "Exploited IP Detection", "Policy Blocklists", "Hash Blocklist (HBL)", "DROP/EDROP Lists"]
+++

## Overview

Spamhaus is the world's most trusted provider of IP and domain reputation data, protecting an estimated 3 billion email users worldwide. Founded in 1998, Spamhaus maintains a suite of real-time blocklists (DNSBLs) that identify IP addresses and domains involved in spam, malware distribution, botnet command-and-control, and other abusive activities.

Spamhaus blocklists are used by the majority of the world's email providers, ISPs, and security companies as a fundamental layer of protection. The organization operates a global network of threat researchers who identify and track malicious infrastructure, making Spamhaus data one of the most reliable indicators of IP and domain reputation available.

Within the Prismatic Platform, Spamhaus provides foundational threat reputation data for the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [security rating](@/glossary/security-rating.md) engine and the [OSINT Core](@/apps/prismatic-osint-core.md) IP/domain assessment pipeline.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **SBL (Spamhaus Block List)** | IPs of verified spammers and spam operations |
| **XBL (Exploits Block List)** | IPs of compromised hosts (bots, proxies, worms) |
| **PBL (Policy Block List)** | Dynamic/residential IPs not authorized for email |
| **DBL (Domain Block List)** | Domains found in spam, phishing, and malware |
| **CSS (Composite Snowshoe)** | Distributed spam infrastructure detection |
| **HBL (Hash Block List)** | Cryptographic hashes of malware and spam content |
| **DROP/EDROP** | Hijacked/stolen IP ranges (do not route or peer) |
| **Botnet C2** | Active botnet command-and-control infrastructure |

### Blocklist Hierarchy

| List | Scope | Recommended Use |
|------|-------|----------------|
| **ZEN** | SBL + XBL + PBL combined | Email filtering (most common) |
| **SBL** | Known spam sources | Strict email policy |
| **XBL** | Exploited endpoints | Bot/malware detection |
| **DBL** | Malicious domains | URL filtering |
| **DROP** | Hijacked IP ranges | Network-level blocking |

## Integration with Prismatic

Spamhaus blocklists are queried via DNS for high-performance real-time lookups, with the Data Query Service providing richer context.

```elixir
# Check IP against Spamhaus ZEN (SBL + XBL + PBL)
{:ok, result} = Spamhaus.check_ip("1.2.3.4")
# => %{
#   ip: "1.2.3.4",
#   listed: true,
#   lists: [
#     %{list: "SBL", code: "127.0.0.2",
#       description: "Spamhaus SBL - Verified spam source"},
#     %{list: "XBL", code: "127.0.0.4",
#       description: "Exploits Block List - Compromised host"}
#   ],
#   sbl_ref: "SBL123456"
# }

# Check domain against DBL
{:ok, result} = Spamhaus.check_domain("malicious-example.com")
# => %{
#   domain: "malicious-example.com",
#   listed: true,
#   lists: [
#     %{list: "DBL", code: "127.0.1.2",
#       description: "Spamhaus DBL - Known spam domain"}
#   ]
# }

# Check if IP is in DROP list (hijacked ranges)
{:ok, result} = Spamhaus.check_drop("1.2.3.4")

# Get the current DROP list (hijacked IP ranges to block)
{:ok, drop_list} = Spamhaus.get_drop_list()
# => %{entries: [%{cidr: "1.2.0.0/16", asn: 1234, country: "XX"}]}

# Batch IP check
{:ok, results} = Spamhaus.batch_check(["1.2.3.4", "5.6.7.8", "9.10.11.12"])

# Check content hash against HBL
{:ok, result} = Spamhaus.check_hash("d41d8cd98f00b204e9800998ecf8427e")
```

### Threat Reputation Pipeline

```elixir
defmodule PrismaticPerimeter.Assessment.ThreatReputation do
  @moduledoc """
  Comprehensive threat reputation scoring using Spamhaus blocklists
  combined with AbuseIPDB and GreyNoise for multi-source validation.
  """

  def assess_ip_reputation(ip_address) do
    tasks = [
      Task.async(fn -> Spamhaus.check_ip(ip_address) end),
      Task.async(fn -> AbuseIpdb.check(ip_address) end),
      Task.async(fn -> GreyNoise.context(ip_address) end)
    ]

    [spamhaus, abuse, greynoise] = Task.await_many(tasks, 10_000)

    {:ok, %{
      ip: ip_address,
      spamhaus_listed: spamhaus[:listed],
      spamhaus_lists: spamhaus[:lists],
      abuse_score: abuse[:abuse_confidence_score],
      greynoise_class: greynoise[:classification],
      combined_reputation: calculate_reputation(spamhaus, abuse, greynoise),
      threat_category: categorize_threat(spamhaus, abuse, greynoise),
      recommended_action: determine_action(spamhaus, abuse, greynoise)
    }}
  end
end
```

## Rate Limits and Access

| Access Method | Rate Limit | Features |
|--------------|-----------|----------|
| **DNSBL (Free)** | 300,000 queries/day | IP/domain blocklist checks |
| **DNSBL (DQS)** | Unlimited | Enhanced data, commercial use |
| **Data Feeds** | Per subscription | Bulk data, research access |
| **DROP/EDROP** | Unlimited | BGP-level blocklists (free) |

### Authentication
Free DNSBL access uses public DNS servers (`zen.spamhaus.org`). Commercial use requires a Data Query Service (DQS) key.

### DNS Query Format
```
# Check IP 1.2.3.4 against ZEN
dig 4.3.2.1.zen.spamhaus.org

# Response 127.0.0.2 = SBL listed
# Response 127.0.0.4 = XBL listed
# NXDOMAIN = not listed
```

## Use Cases

### Email Security
- Filter incoming email using ZEN blocklist
- Block domains in email bodies using DBL
- Detect compromised endpoints sending spam via XBL

### Network Security
- Block hijacked IP ranges at network border using DROP lists
- Identify botnet C2 infrastructure
- Feed reputation into [Perimeter](@/apps/prismatic-perimeter.md) security ratings

### Threat Intelligence
- Correlate with [AbuseIPDB](@/osint/abuseipdb.md) for comprehensive IP reputation
- Cross-reference with [GreyNoise](@/osint/greynoise.md) to distinguish spam from scanning
- Feed blocklist data into [AlienVault OTX](@/osint/alienvault-otx.md) threat pulses

## Related Sources

- [AbuseIPDB](@/osint/abuseipdb.md) - Community-driven IP abuse reporting
- [GreyNoise](@/osint/greynoise.md) - Internet noise and scanner classification
- [PhishTank](@/osint/phishtank.md) - Community phishing URL verification
- [Pulsedive](@/osint/pulsedive.md) - [Threat intelligence](@/glossary/threat-intelligence.md) aggregation with risk scoring
- [ThreatFox](@/osint/threatfox.md) - Malware IOC sharing platform
