+++
title = "Shodan"
weight = 9
[extra]
category = "security"
description = "Internet-wide search engine for discovering connected devices, open ports, services, and vulnerabilities across the global attack surface."
related_terms = ["easm", "censys", "greynoise", "attack-surface", "signal-plurality", "risk-score"]
+++

## Definition

Shodan is a search engine for internet-connected devices that continuously scans the entire IPv4 address space (and increasingly IPv6), cataloging open ports, running services, protocol banners, SSL/TLS certificates, and device metadata. Created by John Matherly in 2009, Shodan fundamentally differs from traditional search engines like Google: rather than indexing web content served over HTTP, Shodan indexes the internet's infrastructure layer -- servers, IoT devices, industrial control systems (ICS/SCADA), databases, network equipment, cameras, and any device that responds to network probes.

Shodan's scanning methodology involves sending crafted packets to every IP address on specific ports, collecting the responses (banners), and indexing the results in a searchable database. A banner is the initial response a service sends when a connection is established -- it typically reveals the software name, version, configuration details, and sometimes even the operating system. This passive reconnaissance data is invaluable for security professionals conducting asset discovery, vulnerability assessment, and exposure monitoring without actively probing target infrastructure.

The platform has become an indispensable tool in the External Attack Surface Management ([EASM](@/glossary/easm.md)) discipline, where organizations need to understand their externally visible footprint from an attacker's perspective. By querying Shodan for assets associated with a target organization, security teams can discover shadow IT, forgotten servers, misconfigured services, and exposed databases that the organization may not know exist.

## Scanning Capabilities

Shodan's scanning infrastructure covers a broad range of protocols and services, providing deep visibility into internet-facing infrastructure:

| Capability | Description | Example Findings |
|-----------|-------------|-----------------|
| **Port scanning** | Identifies open TCP/UDP ports across all IPv4 | SSH on non-standard ports, exposed databases |
| **Banner grabbing** | Captures service identification responses | Software versions, configuration details |
| **SSL/TLS analysis** | Examines certificate chains and cipher suites | Expired certificates, weak protocols, self-signed certs |
| **HTTP content** | Captures HTTP headers and page titles | Admin panels, default credentials pages |
| **Protocol-specific** | Deep inspection of common protocols | Modbus (ICS), MQTT (IoT), RTSP (cameras) |
| **Vulnerability tagging** | Identifies known CVEs from banner data | CVE-matched vulnerable software versions |
| **Organization mapping** | Associates IPs with organizations via WHOIS/BGP | Autonomous System Number (ASN) attribution |
| **Geolocation** | Maps IP addresses to physical locations | Country, city, ISP, coordinates |

### Common Shodan Search Filters

| Filter | Purpose | Example Query |
|--------|---------|---------------|
| `hostname:` | Search by hostname/domain | `hostname:example.com` |
| `org:` | Search by organization name | `org:"Acme Corporation"` |
| `port:` | Filter by open port | `port:3389` (RDP) |
| `product:` | Filter by software product | `product:Apache` |
| `version:` | Filter by software version | `version:2.4.49` (known vuln) |
| `country:` | Filter by country code | `country:CZ` |
| `city:` | Filter by city | `city:Prague` |
| `net:` | Filter by CIDR range | `net:192.168.0.0/16` |
| `ssl:` | Filter by SSL certificate field | `ssl.cert.subject.cn:example.com` |
| `vuln:` | Filter by CVE identifier | `vuln:CVE-2021-44228` (Log4Shell) |
| `has_screenshot:true` | Only results with screenshots | Visual discovery of exposed services |

## API Integration

Shodan provides a RESTful API for programmatic access, enabling automated asset discovery and monitoring workflows:

```elixir
# Shodan API client for Prismatic EASM
defmodule PrismaticPerimeter.Sources.Shodan do
  @moduledoc "Shodan API integration for attack surface discovery"

  @base_url "https://api.shodan.io"

  @type search_result :: %{
    ip: String.t(),
    port: pos_integer(),
    protocol: String.t(),
    banner: String.t(),
    product: String.t() | nil,
    version: String.t() | nil,
    vulns: [String.t()],
    ssl: map() | nil,
    location: map(),
    timestamp: DateTime.t()
  }

  @doc "Search Shodan for hosts matching a query"
  @spec search(String.t(), keyword()) :: {:ok, [search_result()]} | {:error, term()}
  def search(query, opts \\ []) do
    params = %{
      key: api_key(),
      query: query,
      page: Keyword.get(opts, :page, 1),
      minify: Keyword.get(opts, :minify, false)
    }

    case HTTPClient.get("#{@base_url}/shodan/host/search", params: params) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, parse_results(body["matches"])}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body["error"]}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  @doc "Get all information about a specific host"
  @spec host_info(String.t()) :: {:ok, map()} | {:error, term()}
  def host_info(ip) do
    case HTTPClient.get("#{@base_url}/shodan/host/#{ip}", params: %{key: api_key()}) do
      {:ok, %{status: 200, body: body}} -> {:ok, body}
      {:ok, %{status: 404}} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Search for hosts associated with a domain"
  @spec domain_search(String.t()) :: {:ok, [search_result()]} | {:error, term()}
  def domain_search(domain) do
    search("hostname:#{domain}")
  end

  defp api_key, do: Application.get_env(:prismatic_perimeter, :shodan_api_key)
end
```

## Data Model

Shodan's data model captures rich information about each discovered host and service:

| Field | Type | Description |
|-------|------|-------------|
| `ip_str` | String | IPv4 or IPv6 address |
| `port` | Integer | Open port number |
| `transport` | String | `tcp` or `udp` |
| `data` | String | Raw banner text |
| `product` | String | Identified software product |
| `version` | String | Software version |
| `os` | String | Detected operating system |
| `org` | String | Organization (from WHOIS/BGP) |
| `asn` | String | Autonomous System Number |
| `isp` | String | Internet Service Provider |
| `ssl` | Object | SSL/TLS certificate and configuration details |
| `vulns` | Array | Known CVE identifiers matching the service |
| `location` | Object | Country, city, coordinates, region |
| `timestamp` | DateTime | When the scan was performed |
| `hostnames` | Array | Reverse DNS hostnames |
| `domains` | Array | Associated domain names |

## Context in Prismatic

The Prismatic Platform integrates Shodan as a primary data source in the Perimeter module's [EASM](@/glossary/easm.md) asset discovery pipeline. When performing external attack surface management, the platform queries Shodan's API for exposed services, open ports, and banner data associated with target domains and IP ranges. The integration follows a multi-step process:

1. **Discovery**: Query Shodan for all hosts matching target domains, IP ranges, and organization names
2. **Enrichment**: Extract software versions, TLS configurations, and vulnerability tags from banner data
3. **Correlation**: Cross-reference Shodan findings with [Censys](@/glossary/censys.md) and [GreyNoise](@/glossary/greynoise.md) data
4. **Scoring**: Feed validated findings into the [risk scoring](@/glossary/risk-score.md) engine

Shodan findings feed into the platform's epistemic pipeline, where the [Signal Plurality](@/glossary/signal-plurality.md) axiom requires corroboration from at least one additional independent source before a finding can affect security ratings. A service detected by Shodan alone is flagged as "unconfirmed" until Censys or another source provides corroborating evidence.

```elixir
# Shodan integration in EASM discovery pipeline
defmodule PrismaticPerimeter.Discovery.Pipeline do
  @doc "Execute multi-source discovery for a target domain"
  def discover(domain) do
    # Parallel queries to independent sources (Signal Plurality)
    tasks = [
      Task.async(fn -> PrismaticPerimeter.Sources.Shodan.domain_search(domain) end),
      Task.async(fn -> PrismaticPerimeter.Sources.Censys.domain_search(domain) end),
      Task.async(fn -> PrismaticPerimeter.Sources.GreyNoise.context_lookup(domain) end)
    ]

    [shodan_result, censys_result, greynoise_result] =
      Task.await_many(tasks, 30_000)

    # Correlate findings across sources
    correlated = correlate_findings(shodan_result, censys_result, greynoise_result)

    # Score only findings with multi-source confirmation
    scored = Enum.map(correlated, &score_finding/1)

    {:ok, scored}
  end
end
```

## API Tiers and Rate Limits

Shodan offers multiple API access tiers with different capabilities and rate limits:

| Tier | Monthly Credits | Scan Credits | Results/Query | Features |
|------|----------------|-------------|---------------|----------|
| **Free** | 0 | 0 | 0 (search only) | Basic search, no API |
| **Membership** | 100 | 100 | 100 | API access, basic filters |
| **Small Business** | 65,536 | 65,536 | Unlimited | Network monitoring, alerts |
| **Corporate** | 327,680 | 327,680 | Unlimited | Vulnerability detection, full API |
| **Enterprise** | Custom | Custom | Unlimited | Dedicated scanning, SLA |

The Prismatic Platform implements [rate limiting](@/glossary/rate-limiting.md) for Shodan API calls to respect provider quotas and prevent credit exhaustion. The rate limiter uses a token bucket algorithm calibrated to the organization's Shodan tier.

## Ethical and Legal Considerations

| Consideration | Description | Prismatic Approach |
|--------------|-------------|-------------------|
| **Authorization** | Scanning others' infrastructure may have legal implications | Query only for authorized targets |
| **Data sensitivity** | Shodan results may reveal sensitive infrastructure details | [Encryption at rest](@/glossary/encryption-at-rest.md) for all stored results |
| **Responsible disclosure** | Discovered vulnerabilities should be reported | Integrated finding notification workflow |
| **Terms of service** | Shodan ToS restricts certain automated usage patterns | Rate limiting and ToS-compliant queries |
| **Data retention** | Historical data may contain outdated findings | Timestamp-based [time decay](@/glossary/time-decay.md) scoring |

## Comparison with Alternatives

| Feature | Shodan | [Censys](@/glossary/censys.md) | [GreyNoise](@/glossary/greynoise.md) | BinaryEdge |
|---------|--------|--------|-----------|------------|
| **Primary focus** | Service/device discovery | Certificate/host scanning | Noise classification | Threat intelligence |
| **Scan methodology** | Proprietary crawlers | ZMap-based | Passive sensors | Proprietary |
| **Certificate data** | Basic | Deep (CT integration) | Minimal | Moderate |
| **Historical data** | Yes (paid) | Yes (paid) | Limited | Yes |
| **ICS/SCADA coverage** | Extensive | Moderate | Limited | Moderate |
| **API ergonomics** | Good | Good | Excellent | Good |
| **Prismatic role** | Primary discovery | Certificate corroboration | Noise filtering | Not integrated |

## Related Terms

- [EASM](@/glossary/easm.md) - Attack surface management consuming Shodan data as primary source
- [Censys](@/glossary/censys.md) - Complementary internet scan data source for corroboration
- [GreyNoise](@/glossary/greynoise.md) - Internet noise analysis complementing Shodan findings
- [Attack Surface](@/glossary/attack-surface.md) - The externally visible infrastructure Shodan discovers
- [Signal Plurality](@/glossary/signal-plurality.md) - Axiom requiring Shodan data corroboration
- [Risk Score](@/glossary/risk-score.md) - A-F grades informed by Shodan findings
- [Rate Limiting](@/glossary/rate-limiting.md) - API quota management for Shodan integration
- [TLS](@/glossary/tls.md) - Certificate and cipher analysis from Shodan banner data
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Protection of stored Shodan reconnaissance data
- [Time Decay](@/glossary/time-decay.md) - Aging of Shodan findings over time for accuracy

## See Also

- [Architecture](@/architecture/_index.md) - EASM data source architecture
- [Apps](@/apps/_index.md) - Prismatic Perimeter application
- [OSINT](@/osint/_index.md) - Open-source intelligence collection methodology

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)