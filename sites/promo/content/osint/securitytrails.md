+++
title = "SecurityTrails"
weight = 31
[extra]
icon = "globe"
color = "cyan"
category = "global"
type = "domain"
module = "SecurityTrails"
source_type = "domain"
description = "DNS and domain intelligence - comprehensive historical DNS records, WHOIS, and subdomain data"
has_api = true
url = "https://securitytrails.com"
rate_limit = "Free: 50 req/mo, API plans from $50/mo"
capabilities = ["DNS History", "Subdomain Enumeration", "WHOIS History", "Reverse DNS", "IP Neighbors", "Associated Domains"]
+++

## Overview

SecurityTrails is a comprehensive DNS and domain intelligence platform that maintains one of the largest databases of historical DNS records, [WHOIS](@/glossary/whois.md) data, and domain intelligence. The platform continuously monitors DNS changes across the Internet, indexing billions of DNS records and maintaining years of historical data. This enables analysts to track infrastructure changes, discover related domains through shared DNS infrastructure, and map the complete digital footprint of organizations over time.

For [OSINT](@/glossary/osint.md) investigations, SecurityTrails is essential for discovering the full domain and subdomain landscape of a target, identifying infrastructure relationships through shared IP addresses or nameservers, and tracing the historical evolution of an organization's online presence. The platform's subdomain enumeration capability alone makes it indispensable for [attack surface](@/glossary/attack-surface.md) mapping, revealing domains that may not be discoverable through certificate transparency or active scanning.

SecurityTrails differentiates itself through the depth and breadth of its historical DNS database. While services like [DNSDumpster](@/osint/dnsdumpster.md) provide snapshots of current DNS state, SecurityTrails maintains a longitudinal record of how DNS configurations have changed over time. This temporal dimension is critical for investigations: DNS history reveals previous hosting providers, infrastructure migrations, and the timing of configuration changes that may correspond to organizational events.

Within the Prismatic Platform, SecurityTrails serves as the primary DNS intelligence source for [attack surface](@/glossary/attack-surface.md) discovery. Domain and subdomain data feeds into the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module, where it is correlated with [Shodan](@/osint/shodan.md), [Censys](@/osint/censys.md), and [certificate transparency](@/glossary/certificate-transparency.md) data to build comprehensive infrastructure maps.

## Data Sources and Coverage

SecurityTrails collects DNS intelligence through continuous passive monitoring and active resolution across the global DNS infrastructure.

| Data Type | Description | Historical Depth |
|-----------|-------------|-----------------|
| **A Records** | IPv4 address mappings with full history | Years |
| **AAAA Records** | IPv6 address mappings | Years |
| **MX Records** | Mail server configurations | Years |
| **NS Records** | Nameserver delegations | Years |
| **SOA Records** | Zone authority information | Years |
| **TXT Records** | SPF, DKIM, verification records | Years |
| **CNAME Records** | Canonical name aliases | Years |
| **Subdomains** | All discovered subdomains for any domain | Comprehensive |
| **WHOIS Data** | Current and historical registration information | Multiple years |
| **IP Neighbors** | Other domains hosted on the same IP address | Current |
| **Associated Domains** | Domains sharing infrastructure or registrant data | Current |
| **Hosting History** | IP address changes and hosting provider migrations | Multi-year |

### DNS Intelligence Model

```
Domain Query
    |
    v
+--------------------+
| SecurityTrails DB  |
| (Billions of DNS   |
|  records)          |
+--------------------+
    |
    +-- Current DNS state (all record types)
    +-- Historical DNS changes (timestamped)
    +-- Subdomain enumeration (passive + active)
    +-- WHOIS current + historical
    +-- IP neighbors (reverse lookups)
    +-- Associated domains (infrastructure links)
```

## Technical Architecture

SecurityTrails provides a well-documented REST API with JSON responses and consistent endpoint patterns.

| API Endpoint | Path | Purpose |
|-------------|------|---------|
| **Domain Details** | `/v1/domain/{domain}` | Current DNS records and WHOIS |
| **Subdomain List** | `/v1/domain/{domain}/subdomains` | All discovered subdomains |
| **DNS History** | `/v1/history/{domain}/dns/{type}` | Historical DNS record changes |
| **WHOIS History** | `/v1/history/{domain}/whois` | Historical registration changes |
| **IP Neighbors** | `/v1/ips/nearby/{ip}` | Domains sharing same IP |
| **Associated Domains** | `/v1/domain/{domain}/associated` | Infrastructure-linked domains |
| **Reverse DNS** | `/v1/ips/{ip}` | Domains resolving to IP |
| **DSL Search** | `/v1/domains/list` | Domain Search Language queries |

Authentication is via API key in the `APIKEY` header. The free tier provides 50 API queries per month. Paid plans start at $50/month.

## API Integration

```elixir
defmodule Prismatic.Osint.SecurityTrails do
  @moduledoc """
  Adapter for SecurityTrails DNS and domain intelligence platform.
  Provides historical DNS records, subdomain enumeration, WHOIS history,
  and domain infrastructure mapping for attack surface discovery.
  """

  @base_url "https://api.securitytrails.com/v1"

  @doc """
  Get comprehensive domain details including current DNS and WHOIS data.
  """
  @spec domain_details(String.t()) :: {:ok, map()} | {:error, term()}
  def domain_details(domain) do
    with {:ok, response} <- api_get("/domain/#{domain}") do
      {:ok, %{
        domain: domain,
        a_records: get_in(response, ["current_dns", "a", "values"]),
        aaaa_records: get_in(response, ["current_dns", "aaaa", "values"]),
        mx_records: get_in(response, ["current_dns", "mx", "values"]),
        ns_records: get_in(response, ["current_dns", "ns", "values"]),
        soa_records: get_in(response, ["current_dns", "soa", "values"]),
        txt_records: get_in(response, ["current_dns", "txt", "values"]),
        alexa_rank: response["alexa_rank"],
        hostname: response["hostname"]
      }}
    end
  end

  @doc """
  Enumerate all discovered subdomains for a domain.
  """
  @spec subdomains(String.t()) :: {:ok, list(String.t())} | {:error, term()}
  def subdomains(domain) do
    with {:ok, response} <- api_get("/domain/#{domain}/subdomains") do
      subs = Enum.map(response["subdomains"], &"#{&1}.#{domain}")
      {:ok, subs}
    end
  end

  @doc """
  Get historical DNS records for a domain by record type.
  """
  @spec dns_history(String.t(), String.t()) :: {:ok, list(map())} | {:error, term()}
  def dns_history(domain, record_type \\ "a") do
    with {:ok, response} <- api_get("/history/#{domain}/dns/#{record_type}") do
      {:ok, response["records"]}
    end
  end

  @doc """
  Get WHOIS history showing registration changes over time.
  """
  @spec whois_history(String.t()) :: {:ok, list(map())} | {:error, term()}
  def whois_history(domain) do
    with {:ok, response} <- api_get("/history/#{domain}/whois") do
      {:ok, response["result"]["items"]}
    end
  end

  @doc """
  Find domains sharing the same IP infrastructure.
  """
  @spec ip_neighbors(String.t()) :: {:ok, map()} | {:error, term()}
  def ip_neighbors(ip) do
    api_get("/ips/nearby/#{ip}")
  end

  @doc """
  Find domains associated through shared infrastructure or registrant data.
  """
  @spec associated_domains(String.t()) :: {:ok, map()} | {:error, term()}
  def associated_domains(domain) do
    api_get("/domain/#{domain}/associated")
  end

  defp api_get(endpoint) do
    url = "#{@base_url}#{endpoint}"
    headers = [{"APIKEY", api_key()}]

    case Prismatic.Http.get(url, headers) do
      {:ok, %{status: 200, body: body}} -> {:ok, Jason.decode!(body)}
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end
end
```

### Attack Surface Discovery Pipeline

```elixir
defmodule PrismaticPerimeter.Discovery.DnsIntelligence do
  @moduledoc """
  Discovers the complete DNS footprint of an organization using
  SecurityTrails as the primary intelligence source, correlated
  with certificate transparency and internet scanning data.
  """

  @spec discover_attack_surface(String.t()) :: {:ok, map()} | {:error, term()}
  def discover_attack_surface(domain) do
    tasks = [
      Task.async(fn -> SecurityTrails.domain_details(domain) end),
      Task.async(fn -> SecurityTrails.subdomains(domain) end),
      Task.async(fn -> SecurityTrails.associated_domains(domain) end),
      Task.async(fn -> Crtsh.enumerate_subdomains(domain) end)
    ]

    [details, subs, associated, ct_subs] = Task.await_many(tasks, 20_000)

    all_subdomains = merge_subdomains(extract_ok(subs), extract_ok(ct_subs))

    {:ok, %{
      domain: domain,
      dns_details: extract_ok(details),
      subdomains: all_subdomains,
      subdomain_count: length(all_subdomains),
      associated_domains: extract_ok(associated),
      discovery_sources: [:securitytrails, :certificate_transparency],
      discovered_at: DateTime.utc_now()
    }}
  end
end
```

## Use Cases

### Attack Surface Mapping

SecurityTrails is the foundational tool for mapping an organization's complete domain infrastructure as part of EASM assessments.

- Enumerate all subdomains to discover the full attack surface
- Identify shadow IT and forgotten infrastructure through historical DNS
- Map infrastructure relationships through shared IPs and nameservers
- Feed discovered domains into [Shodan](@/osint/shodan.md) and [Censys](@/osint/censys.md) for service discovery

### Historical Infrastructure Analysis

DNS history reveals infrastructure decisions, migrations, and potential security incidents over time.

- Track domain hosting changes to identify infrastructure migrations
- Discover previous hosting providers and CDN configurations
- Identify DNS changes that may correlate with security incidents
- Build infrastructure timelines for investigation reports

### Domain Intelligence and Brand Protection

- Discover domains registered by the same registrant through reverse WHOIS
- Identify infrastructure-linked domains sharing IPs or nameservers
- Track WHOIS changes that may indicate domain transfers or hijacks
- Monitor for new subdomains that may indicate unauthorized changes

### Threat Actor Infrastructure Mapping

- Pivot from known malicious domains to discover related infrastructure
- Track DNS changes in suspected C2 infrastructure
- Identify hosting patterns used by specific threat actors
- Cross-reference with [VirusTotal](@/osint/virustotal.md) for threat correlation

## Data Quality and Reliability

| Quality Dimension | Assessment | Notes |
|------------------|------------|-------|
| **Completeness** | Very High | One of the largest DNS databases globally |
| **Historical Depth** | Excellent | Years of DNS change history |
| **Subdomain Coverage** | Very High | Passive + active enumeration methods |
| **Timeliness** | High | Continuous monitoring and indexing |
| **Accuracy** | High | Direct DNS observation data |
| **API Quality** | Excellent | Well-documented, consistent REST API |

## Platform Integration

| Component | Integration | Purpose |
|-----------|-------------|---------|
| **Perimeter EASM** | Primary DNS intelligence | Subdomain and infrastructure discovery |
| **Attack Surface** | Domain enumeration | Complete attack surface mapping |
| **Investigation** | DNS history | Infrastructure timeline construction |
| **Brand Protection** | Associated domains | Related domain monitoring |

## NABLA Compliance

| Axiom | Implementation |
|-------|---------------|
| **Signal Plurality** | SecurityTrails DNS correlated with crt.sh, DNSDumpster, and active scanning |
| **Contradiction Preservation** | DNS discrepancies between sources preserved as investigation leads |
| **Provenance Mandatory** | All DNS data tagged with SecurityTrails source and observation timestamp |
| **Time Decay** | DNS records timestamped; historical data with first/last seen dates |

## Performance Metrics

| Metric | Target | Typical |
|--------|--------|---------|
| **Domain Details** | < 1s | ~500ms |
| **Subdomain Enumeration** | < 2s | ~1s |
| **DNS History** | < 2s | ~800ms |
| **WHOIS History** | < 2s | ~1s |
| **Associated Domains** | < 2s | ~1.2s |
| **Full Attack Surface Scan** | < 20s | ~10s (4 parallel queries) |

## Related Resources

### DNS and Domain Intelligence
- [DNSDumpster](@/osint/dnsdumpster.md) - Additional DNS reconnaissance
- [ViewDNS](@/osint/viewdns.md) - Reverse IP and DNS toolkit
- [WhoisXML API](@/osint/whoisxml.md) - WHOIS and DNS intelligence

### Internet Scanning
- [Censys](@/osint/censys.md) - Internet-wide scanning with certificate intelligence
- [Shodan](@/osint/shodan.md) - Device and service discovery for discovered IPs

### Certificate Intelligence
- [crt.sh](@/osint/crtsh.md) - Certificate transparency for subdomain discovery
- [SSLMate](@/osint/sslmate.md) - Certificate monitoring service

### Platform Components
- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - EASM with DNS-layer discovery
