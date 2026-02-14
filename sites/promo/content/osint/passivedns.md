+++
title = "PassiveDNS"
weight = 62
[extra]
category = "global"
type = "dns"
module = "PassiveDns"
description = "Passive DNS databases aggregating historical DNS resolution data"
has_api = true
url = "https://passivedns.mnemonic.no"
rate_limit = "API key required"
capabilities = ["DNS History", "Domain Tracking", "IP Resolution History", "Infrastructure Mapping", "Fast-Flux Detection", "Domain Clustering"]
+++

## Overview

Passive DNS databases collect and store DNS resolution data observed from real DNS traffic without actively querying authoritative servers. This creates a historical record of which domains resolved to which IP addresses over time. Multiple organizations maintain passive DNS databases including Farsight DNSDB, CIRCL, and mnemonic. These are essential for [threat intelligence](@/glossary/threat-intelligence.md), attribution, and infrastructure investigation.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Forward DNS** | Domain to IP resolution history |
| **Reverse DNS** | IP to domain resolution history |
| **Record Types** | A, AAAA, CNAME, MX, NS, SOA, TXT |
| **First/Last Seen** | Temporal bounds of resolutions |
| **Count** | Number of times resolution observed |
| **Sensor Data** | Which sensor networks observed the resolution |

## Use Cases

### Threat Investigation
- Trace domain infrastructure changes over time
- Identify fast-flux networks through rapid DNS changes
- Map shared infrastructure between threat actors
- Discover related domains through shared IP history

### Attribution
- Link domains through historical co-hosting
- Identify infrastructure reuse across campaigns
- Track hosting provider changes
- Build temporal infrastructure graphs

### Brand Protection
- Detect domains previously resolving to phishing infrastructure
- Track DNS changes for monitored domains
- Identify domain parking and resale activity
- Monitor nameserver changes

## Integration

```elixir
# Query passive DNS for domain
{:ok, records} = PassiveDns.query("example.com", type: :forward)

# Reverse lookup - what domains pointed to this IP
{:ok, domains} = PassiveDns.query("1.2.3.4", type: :reverse)

# Time-bounded query
{:ok, records} = PassiveDns.query("example.com",
  from: ~U[2025-01-01 00:00:00Z],
  to: ~U[2026-01-01 00:00:00Z])
```

## Related Sources

- [SecurityTrails](/osint/securitytrails/) - DNS and domain intelligence
- [CIRCL](/osint/circl-lu/) - CIRCL passive DNS and SSL
- [RiskIQ](/osint/riskiq/) - Microsoft passive DNS
- [DNSDumpster](/osint/dnsdumpster/) - Free DNS recon
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md)
