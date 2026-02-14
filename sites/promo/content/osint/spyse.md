+++
title = "Spyse"
weight = 15
[extra]
category = "global"
type = "ip"
module = "Spyse"
description = "Internet assets search engine combining DNS, WHOIS, certificates, and infrastructure data"
has_api = true
url = "https://spyse.com"
rate_limit = "100 req/day (free), 10000 req/day (pro), custom (enterprise)"
capabilities = ["Domain Intelligence", "IP Lookup", "Certificate Search", "DNS Records", "WHOIS Data", "Subdomain Discovery", "Technology Profiling", "AS Lookup"]
+++

## Overview

Spyse is an Internet assets search engine designed for cybersecurity professionals. It aggregates data from multiple scanning and passive collection sources into a unified platform, providing deep visibility into domains, IP addresses, SSL certificates, DNS records, autonomous systems, and the relationships between them.

Spyse differentiates itself through its relational data model -- rather than presenting isolated data points, it maps connections between Internet assets, enabling analysts to pivot from one entity to related infrastructure effortlessly.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Domains** | Registration, DNS, technology stack, linked IPs |
| **Subdomains** | Passive enumeration from multiple sources |
| **IP Addresses** | Geolocation, ports, services, hosting provider |
| **SSL Certificates** | Issuance, expiry, SANs, chain analysis |
| **DNS Records** | A, AAAA, MX, NS, TXT, SOA, CNAME history |
| **[WHOIS](@/glossary/whois.md)** | Registration, registrar, dates, contact data |
| **Autonomous Systems** | ASN lookup, prefix lists, peering |
| **Technologies** | Web frameworks, CMS, CDN, analytics detection |
| **CVEs** | Vulnerability mapping based on detected software |

### Data Relationships

Spyse maps bidirectional relationships between entities:
- Domain -> IPs -> Other domains on same IP
- Domain -> Certificates -> Other domains in SANs
- Domain -> MX records -> Email infrastructure
- IP -> ASN -> Other IPs in same network

## Integration with Prismatic

Spyse serves as a comprehensive Internet intelligence source within the Prismatic platform, particularly for the [Prismatic Perimeter](/apps/prismatic-perimeter/) [attack surface](@/glossary/attack-surface.md) discovery and the [OSINT Core](/apps/prismatic-osint-core/) enrichment pipeline.

```elixir
# Get comprehensive domain intelligence
{:ok, domain} = Spyse.domain("example.com")
# => %{
#   name: "example.com",
#   dns: %{a: ["93.184.216.34"], mx: ["mail.example.com"], ns: ["ns1.example.com"]},
#   whois: %{registrar: "Example Registrar", created: ~D[1995-08-14]},
#   technologies: ["nginx", "React", "Google Analytics"],
#   certificate: %{issuer: "DigiCert", expires: ~D[2025-01-15]},
#   alexa_rank: 12345
# }

# Discover subdomains
{:ok, subdomains} = Spyse.subdomains("example.com")
# => ["www.example.com", "mail.example.com", "api.example.com", ...]

# IP intelligence
{:ok, ip_info} = Spyse.ip("93.184.216.34")

# Search by technology
{:ok, results} = Spyse.search(:domain,
  filters: [%{type: "technology", operator: "eq", value: "WordPress 5.x"}]
)

# Certificate search
{:ok, certs} = Spyse.search(:certificate,
  filters: [%{type: "domain", operator: "contains", value: "example.com"}]
)

# DNS history
{:ok, history} = Spyse.dns_history("example.com", type: :a)

# AS lookup
{:ok, as_info} = Spyse.as(13335)
```

### Infrastructure Mapping Pipeline

```elixir
defmodule PrismaticPerimeter.Discovery.InfrastructureMapper do
  @moduledoc """
  Maps complete infrastructure using Spyse relationship data.
  """

  def map_infrastructure(domain) do
    with {:ok, domain_data} <- Spyse.domain(domain),
         {:ok, subdomains} <- Spyse.subdomains(domain),
         {:ok, certificates} <- Spyse.search(:certificate, domain_filter(domain)) do
      {:ok, %{
        primary_domain: domain_data,
        subdomains: subdomains,
        unique_ips: extract_unique_ips(domain_data, subdomains),
        certificates: certificates,
        technology_stack: domain_data.technologies,
        related_domains: find_related_via_certs(certificates)
      }}
    end
  end
end
```

## Rate Limits and Access

| Tier | Queries/Day | Search Results | Features |
|------|------------|---------------|----------|
| **Free** | 100 | 25 per query | Basic lookups, limited search |
| **Pro** | 10,000 | 1,000 per query | Full API, bulk operations |
| **Business** | 50,000 | 10,000 per query | Priority scanning, webhooks |
| **Enterprise** | Custom | Unlimited | Dedicated infrastructure |

### Authentication
API token required for all API access. Free tier available with registration.

## Use Cases

### Attack Surface Discovery
- Map complete domain infrastructure for [Perimeter](/apps/prismatic-perimeter/) assessments
- Discover shadow domains and forgotten subdomains
- Identify shared hosting relationships

### Competitive Intelligence
- Analyze competitor technology stacks
- Track infrastructure changes over time
- Identify vendor relationships through DNS and certificates

### Threat Investigation
- Pivot from one IOC to related infrastructure
- Track domain registration patterns
- Identify bulletproof hosting through ASN analysis

## Related Sources

- [Censys](/osint/censys/) - Internet-wide scanning with certificate intelligence
- [Shodan](/osint/shodan/) - Device and service discovery
- [crt.sh](/osint/crtsh/) - [Certificate Transparency](@/glossary/certificate-transparency.md) log search
- [VirusTotal](/osint/virustotal/) - Domain reputation and [threat intelligence](@/glossary/threat-intelligence.md)
- [ARES](/osint/ares/) - Czech business [registry](@/glossary/registry-otp.md) for entity correlation
