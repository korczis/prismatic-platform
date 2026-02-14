+++
title = "crt.sh"
weight = 16
[extra]
category = "global"
type = "certificate"
module = "Crtsh"
description = "Certificate Transparency log search engine for discovering domains and monitoring certificates"
has_api = true
url = "https://crt.sh"
rate_limit = "No official limit, recommended 1 req/sec"
capabilities = ["Certificate Search", "Domain Discovery", "Subdomain Enumeration", "Certificate Monitoring", "CA Analysis", "Wildcard Detection"]
+++

## Overview

crt.sh is a web interface and API for searching [Certificate Transparency](@/glossary/certificate-transparency.md) (CT) logs, operated by Sectigo (formerly Comodo CA). Certificate Transparency is a framework (RFC 6962) that requires Certificate Authorities to publicly log every SSL/[TLS](@/glossary/tls.md) certificate they issue. This creates a comprehensive, append-only record of all publicly trusted certificates.

For security professionals, crt.sh is an indispensable tool for subdomain discovery, certificate monitoring, and detecting unauthorized certificate issuance. Since organizations must obtain certificates for their web services, CT logs effectively reveal the existence of subdomains and services that might otherwise be hidden.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Certificates** | Every publicly trusted certificate from CT logs |
| **Domains** | All domain names from certificate Common Names and SANs |
| **Subdomains** | Subdomain discovery through certificate SAN fields |
| **Certificate Authorities** | Issuer information and CA hierarchies |
| **Timestamps** | Certificate issuance and expiry dates |
| **Precertificates** | Pre-issuance certificates from CT logs |
| **Wildcard Certs** | Wildcard certificate detection (*.example.com) |

### How Certificate Transparency Works

```
CA issues cert for *.example.com
    |
    v
CT Log records the certificate (append-only)
    |
    v
crt.sh indexes the CT log entry
    |
    v
Prismatic queries crt.sh for "example.com"
    |
    v
Discovers: www, mail, api, staging, dev, internal ...
```

## Integration with Prismatic

crt.sh is a primary source for the [Prismatic Perimeter](/apps/prismatic-perimeter/) subdomain discovery pipeline and feeds into the [OSINT Core](/apps/prismatic-osint-core/) intelligence aggregation.

```elixir
# Search certificates by domain
{:ok, certs} = Crtsh.search("example.com")
# => [
#   %{id: 12345, issuer_ca_id: 1234, issuer_name: "DigiCert",
#     common_name: "*.example.com", name_value: "*.example.com",
#     not_before: ~U[2024-01-01 00:00:00Z], not_after: ~U[2025-01-01 00:00:00Z]},
#   ...
# ]

# Search with wildcard matching
{:ok, certs} = Crtsh.search("%.example.com")

# Extract unique subdomains from certificate SANs
{:ok, subdomains} = Crtsh.enumerate_subdomains("example.com")
# => ["www.example.com", "mail.example.com", "api.example.com",
#     "staging.example.com", "dev.example.com", "vpn.example.com"]

# Get specific certificate details
{:ok, cert} = Crtsh.get_certificate(12345)

# Monitor for new certificates (detect shadow IT, unauthorized issuance)
{:ok, new_certs} = Crtsh.search("example.com", exclude: "expired")

# Search by organization
{:ok, org_certs} = Crtsh.search_organization("Example Corp")
```

### Subdomain Discovery Pipeline

```elixir
defmodule PrismaticPerimeter.Discovery.SubdomainEnumerator do
  @moduledoc """
  Discovers subdomains using Certificate Transparency logs.
  Primary discovery method for the Perimeter EASM pipeline.
  """

  def enumerate(domain) do
    with {:ok, ct_subdomains} <- Crtsh.enumerate_subdomains(domain),
         {:ok, censys_subdomains} <- Censys.enumerate_subdomains(domain),
         {:ok, spyse_subdomains} <- Spyse.subdomains(domain) do
      all_subdomains =
        [ct_subdomains, censys_subdomains, spyse_subdomains]
        |> List.flatten()
        |> Enum.uniq()
        |> Enum.sort()

      {:ok, %{
        domain: domain,
        subdomains: all_subdomains,
        total_count: length(all_subdomains),
        sources: %{
          crtsh: length(ct_subdomains),
          censys: length(censys_subdomains),
          spyse: length(spyse_subdomains)
        }
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required (fully public) |
| **Rate Limit** | No official limit; recommended 1 request/second |
| **Output Formats** | HTML, JSON (append `?output=json`) |
| **Database** | [PostgreSQL](@/glossary/postgresql.md)-backed, direct SQL queries via Atom feed |
| **Cost** | Completely free |

### Best Practices
- Cache results aggressively (CT logs are append-only)
- Use `%.domain.com` syntax for wildcard subdomain matching
- Filter out expired certificates for current infrastructure mapping
- Deduplicate results as the same domain appears in many certificates

## Use Cases

### Subdomain Discovery
- Primary reconnaissance technique for [attack surface mapping](/apps/prismatic-perimeter/)
- Discover internal hostnames inadvertently exposed in certificates
- Find staging, development, and test environments

### Certificate Monitoring
- Detect unauthorized certificate issuance for your domains
- Monitor certificate expiry across the organization
- Identify rogue CAs issuing certificates for your domains

### Security Research
- Track certificate issuance patterns across threat actor infrastructure
- Identify phishing domains using look-alike certificates
- Monitor newly created domains for brand abuse

## Related Sources

- [Censys](/osint/censys/) - Certificate search with host correlation
- [Spyse](/osint/spyse/) - DNS and certificate intelligence combined
- [Shodan](/osint/shodan/) - SSL certificate analysis on discovered hosts
- [URLScan](/osint/urlscan/) - Visual verification of discovered subdomains
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach data for discovered domains
