+++
title = "Censys"
weight = 11
[extra]
category = "global"
type = "ip"
module = "Censys"
description = "Internet-wide scanning platform for discovering hosts, certificates, and services"
has_api = true
url = "https://search.censys.io"
rate_limit = "250 req/5min (free), 500 req/5min (researcher), custom (enterprise)"
capabilities = ["Host Search", "Certificate Search", "Service Discovery", "Subdomain Enumeration", "Risk Assessment", "Historical Data", "Cloud Asset Discovery"]
+++

## Overview

Censys is an Internet intelligence platform founded by researchers at the University of Michigan who created ZMap, the fastest Internet-wide scanner. Censys continuously scans the entire IPv4 address space and popular IPv6 ranges, indexing every reachable host, service, and certificate into a searchable database.

Unlike simple port scanners, Censys performs deep application-layer handshakes, capturing full [TLS](@/glossary/tls.md) certificates, HTTP responses, banner data, and [protocol](@/glossary/protocol.md)-specific metadata. This makes it an essential tool for [attack surface](@/glossary/attack-surface.md) management, certificate intelligence, and security research.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Hosts** | Every Internet-accessible host with open ports |
| **Services** | Protocol-specific data (HTTP, SSH, FTP, SMTP, etc.) |
| **TLS Certificates** | Full X.509 certificate chain analysis |
| **Autonomous Systems** | ASN ownership and routing data |
| **Cloud Assets** | AWS, Azure, GCP resource identification |
| **Software** | CPE-based software identification and versioning |
| **Vulnerabilities** | [CVE](@/glossary/cve.md) mapping based on detected software versions |
| **Historical** | Point-in-time snapshots of host configurations |

### Certificate Transparency

Censys ingests all [Certificate Transparency](@/glossary/certificate-transparency.md) (CT) logs, providing a comprehensive view of every publicly trusted certificate ever issued. This enables:

- Subdomain discovery from certificate SANs
- Certificate expiry monitoring
- Rogue certificate detection
- CA trust chain analysis

## Integration with Prismatic

Censys serves as a primary data source for the [Prismatic Perimeter](/apps/prismatic-perimeter/) [EASM](@/glossary/easm.md) module, providing the foundation for asset discovery and attack surface enumeration.

```elixir
# Search for hosts by organization
{:ok, results} = Censys.search_hosts("services.tls.certificates.leaf_data.subject.organization: \"Example Corp\"")

# Get detailed host information
{:ok, host} = Censys.get_host("1.2.3.4")
# => %{
#   ip: "1.2.3.4",
#   services: [
#     %{port: 443, service_name: "HTTP", transport_protocol: "TCP",
#       tls: %{certificate: %{...}}, http: %{response: %{...}}}
#   ],
#   autonomous_system: %{asn: 13335, name: "CLOUDFLARENET"},
#   location: %{country: "US", city: "San Francisco"}
# }

# Search certificates by domain
{:ok, certs} = Censys.search_certs("names: example.com")

# Enumerate subdomains via certificate SANs
{:ok, subdomains} = Censys.enumerate_subdomains("example.com")

# Get aggregate statistics
{:ok, stats} = Censys.aggregate_hosts(
  "services.port: 443 AND services.http.response.status_code: 200",
  field: "services.tls.certificates.leaf_data.issuer.organization"
)

# Bulk host lookup
{:ok, bulk_results} = Censys.bulk_hosts(["1.2.3.4", "5.6.7.8"])
```

### Attack Surface Discovery Pipeline

```elixir
defmodule PrismaticPerimeter.Discovery.CensysScanner do
  @moduledoc """
  Uses Censys to discover all Internet-facing assets for a target domain.
  """

  def discover_attack_surface(domain) do
    with {:ok, cert_hosts} <- discover_via_certificates(domain),
         {:ok, dns_hosts} <- discover_via_dns(domain),
         {:ok, org_hosts} <- discover_via_organization(domain) do
      all_hosts = merge_and_deduplicate(cert_hosts, dns_hosts, org_hosts)
      {:ok, enrich_with_services(all_hosts)}
    end
  end

  defp discover_via_certificates(domain) do
    Censys.search_certs("names: #{domain}")
  end

  defp discover_via_dns(domain) do
    Censys.search_hosts("dns.names: #{domain}")
  end

  defp discover_via_organization(domain) do
    Censys.search_hosts("services.tls.certificates.leaf_data.subject.common_name: #{domain}")
  end
end
```

## Rate Limits and Access

| Tier | Queries/5 min | Results/Query | Features |
|------|--------------|---------------|----------|
| **Free (Community)** | 250 | 100 | Basic search, host/cert view |
| **Researcher** | 500 | 500 | Advanced search, aggregations |
| **Teams** | 5,000 | 10,000 | Risk assessment, dashboards |
| **Enterprise** | Custom | Unlimited | Full API, ASM platform, integrations |

### Authentication
All API requests require an API ID and Secret passed via HTTP Basic Auth.

## Use Cases

### External Attack Surface Management
- Discover all Internet-facing assets for an organization
- Map shadow IT and forgotten infrastructure
- Monitor certificate health and expiry across the enterprise

### Threat Intelligence
- Track threat actor infrastructure changes
- Identify C2 servers by certificate or banner fingerprints
- Correlate with [Shodan](/osint/shodan/) for comprehensive coverage

### Compliance Monitoring
- Verify TLS configuration meets compliance standards
- Identify deprecated protocol usage (SSLv3, TLS 1.0)
- Monitor for unauthorized service exposure

## Related Sources

- [Shodan](/osint/shodan/) - Internet device search engine with banner grabbing
- [crt.sh](/osint/crtsh/) - Certificate Transparency log search
- [Spyse](/osint/spyse/) - Internet assets search engine
- [GreyNoise](/osint/greynoise/) - Distinguish scanners from targeted attacks
- [AbuseIPDB](/osint/abuseipdb/) - IP reputation and abuse reporting
