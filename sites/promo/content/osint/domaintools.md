+++
title = "DomainTools"
weight = 64
[extra]
category = "global"
type = "domain"
module = "DomainTools"
description = "Premium domain intelligence with WHOIS history, hosting, and risk scores"
has_api = true
url = "https://domaintools.com"
rate_limit = "API key required, enterprise plans"
capabilities = ["WHOIS History", "Reverse WHOIS", "Domain Risk Score", "Hosting History", "Domain Monitor", "Iris Investigation"]
+++

## Overview

DomainTools is the enterprise-grade domain intelligence platform trusted by security operations centers, [threat intelligence](@/glossary/threat-intelligence.md) teams, and law enforcement. It maintains the most comprehensive [WHOIS](@/glossary/whois.md) database globally with historical records dating back to the early internet. The Iris investigation platform provides connected threat intelligence through domain-centric analysis.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **WHOIS Records** | Current and historical registration data |
| **Hosting History** | IP address and nameserver changes over time |
| **[Risk Score](@/glossary/risk-score.md)s** | Domain risk assessment (0-100) |
| **Reverse WHOIS** | Domains sharing registrant details |
| **DNS Footprint** | Complete DNS record set with history |
| **Iris Investigate** | Connected infrastructure analysis |

## Use Cases

### Threat Intelligence
- Domain-centric threat investigation using Iris
- Infrastructure profiling through WHOIS patterns
- Phishing domain detection and attribution
- Brand impersonation monitoring

### Investigation
- Track domain ownership changes over years
- Identify domain registration patterns of threat actors
- Map connected infrastructure through registrant pivots
- Historical infrastructure reconstruction

### Brand Protection
- New domain registration monitoring
- Typosquatting detection and alerting
- Lookalike domain identification
- Trademark infringement evidence collection

## Integration

```elixir
# Domain profile
{:ok, profile} = DomainTools.profile("example.com")

# WHOIS history
{:ok, history} = DomainTools.whois_history("example.com")

# Reverse WHOIS by registrant
{:ok, domains} = DomainTools.reverse_whois("John Smith")

# Risk score
{:ok, risk} = DomainTools.risk_score("suspicious-domain.com")
```

## Related Sources

- [WhoisXML API](/osint/whoisxml/) - WHOIS and DNS intelligence
- [SecurityTrails](/osint/securitytrails/) - DNS history
- [RiskIQ](/osint/riskiq/) - Passive DNS and web intelligence
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md)
- [DNSDumpster](/osint/dnsdumpster/) - Free DNS recon
