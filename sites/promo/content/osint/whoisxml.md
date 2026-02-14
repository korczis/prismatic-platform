+++
title = "WhoisXML API"
weight = 44
[extra]
category = "global"
type = "domain"
module = "WhoisXml"
description = "Comprehensive WHOIS, DNS, and IP intelligence with historical data"
has_api = true
url = "https://whoisxmlapi.com"
rate_limit = "500 req/month (free), tiered plans available"
capabilities = ["WHOIS Lookup", "DNS Intelligence", "Reverse WHOIS", "Domain Availability", "IP Geolocation", "Subdomain Discovery"]
+++

## Overview

WhoisXML API provides enterprise-grade domain and IP intelligence through a comprehensive suite of APIs. It maintains one of the largest [WHOIS](@/glossary/whois.md) databases globally, with historical records spanning over a decade. The platform aggregates WHOIS registration data, DNS records, IP geolocation, and subdomain intelligence into a unified API that powers security operations, brand protection, and investigative research.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **WHOIS Records** | Registrant, admin, tech contacts, dates, registrar |
| **Historical WHOIS** | Complete change history of domain ownership |
| **DNS Records** | A, AAAA, MX, NS, SOA, TXT, CNAME records |
| **Reverse DNS** | Domains sharing the same IP or nameserver |
| **Subdomains** | Discovered subdomains with DNS resolution |
| **IP Geolocation** | Country, city, ISP, organization, coordinates |
| **Domain Reputation** | Malware, phishing, spam scores |

## Use Cases

### Attack Surface Mapping
- Enumerate all domains owned by a target organization
- Discover subdomains and shadow IT through passive DNS
- Identify shared hosting infrastructure
- Map domain registration patterns

### Brand Protection
- Monitor new domain registrations matching brand keywords
- Detect typosquatting and homograph attacks
- Track domain ownership changes
- Identify counterfeit domains

### Threat Investigation
- Trace domain ownership chains through historical WHOIS
- Correlate adversary infrastructure via reverse WHOIS
- Identify domains registered with the same details
- Map command-and-control infrastructure

## Integration

```elixir
# WHOIS lookup
{:ok, whois} = WhoisXml.lookup("example.com")

# Historical WHOIS
{:ok, history} = WhoisXml.history("example.com")

# Reverse WHOIS by registrant
{:ok, domains} = WhoisXml.reverse("John Smith", type: :registrant)

# Subdomain discovery
{:ok, subs} = WhoisXml.subdomains("example.com")
```

## API Products

| Product | Description |
|---------|-------------|
| WHOIS API | Real-time and parsed WHOIS data |
| DNS Lookup | All record types with propagation check |
| Reverse WHOIS | Search by registrant details |
| Subdomain Lookup | Passive subdomain enumeration |
| Domain Reputation | Threat scoring and categorization |
| Website Categorization | Content classification |
| IP Geolocation | Physical and network location |
| Email Verification | Deliverability and existence check |

## Related Sources

- [SecurityTrails](/osint/securitytrails/) - DNS history and domain intelligence
- [Censys](/osint/censys/) - Certificate-based domain discovery
- [DNSDumpster](/osint/dnsdumpster/) - Free DNS reconnaissance
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md) logs
- [Shodan](/osint/shodan/) - IP-level service discovery
