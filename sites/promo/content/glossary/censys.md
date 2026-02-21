+++
title = "Censys"
weight = 9
[extra]
category = "security"
description = "Internet-wide scan data platform providing comprehensive visibility into hosts, certificates, and services across the public internet."
related_terms = ["shodan", "easm", "signal-plurality", "attack-surface", "greynoise", "tls", "risk-score"]
+++

## Definition

Censys is a security intelligence platform that performs continuous internet-wide scans, cataloging hosts, services, certificates, and software across the public internet. Founded in 2013 by Zakir Durumeric, David Adrian, and J. Alex Halderman at the University of Michigan, Censys emerged from academic research on internet-wide network scanning and built upon the ZMap scanner -- a tool capable of scanning the entire IPv4 address space in under 45 minutes. This academic pedigree distinguishes Censys from commercial-first alternatives, bringing rigorous methodology and reproducible scanning practices to the security intelligence domain.

Censys differentiates itself through its deep focus on TLS/SSL certificate transparency, its structured and strongly-typed data model, and its comprehensive coverage of the X.509 certificate ecosystem. While [Shodan](@/glossary/shodan.md) excels at service and device discovery through banner grabbing, Censys provides superior visibility into the certificate landscape -- tracking certificate issuance, expiration, chain validity, and compliance with certificate transparency (CT) requirements. This complementary focus makes Censys an essential corroborating data source for multi-signal security assessments.

The platform offers both a web interface for interactive exploration and a RESTful API for programmatic integration. Censys continuously refreshes its dataset through regular full-internet scans, maintaining a historical record of how the internet's infrastructure evolves over time. This longitudinal data enables trend analysis, tracking how an organization's [attack surface](@/glossary/attack-surface.md) changes across weeks, months, and years.

## Scanning Methodology

Censys's scanning infrastructure is built on ZMap and ZGrab, providing a two-phase approach to internet-wide data collection:

| Phase | Tool | Purpose | Performance |
|-------|------|---------|-------------|
| **Host Discovery** | ZMap | SYN scan across all IPv4 on target ports | Full IPv4 in < 45 minutes |
| **Service Probing** | ZGrab2 | Application-layer handshake and data collection | Protocol-specific deep inspection |
| **Certificate Collection** | CT Log Monitors | Certificate Transparency log aggregation | Continuous, near-real-time |
| **Data Enrichment** | Censys Pipeline | ASN, geolocation, WHOIS, reverse DNS | Automated post-processing |

The two-phase approach first identifies live hosts through rapid TCP SYN scanning (ZMap), then performs detailed application-layer probes (ZGrab2) to collect service banners, TLS certificates, HTTP headers, and protocol-specific metadata. This separation allows Censys to scan efficiently without sacrificing depth of inspection.

```
ZMap (SYN scan)  -->  Responsive IPs  -->  ZGrab2 (service probes)
                                                    |
                                           +--------+--------+
                                           |        |        |
                                         HTTP     TLS    Protocol-
                                        Headers   Certs   Specific
                                                    |
                                           CT Log Integration
                                                    |
                                           Censys Search Index
```

## Data Model

Censys provides a well-structured data model organized around three primary entities:

| Entity | Description | Key Fields |
|--------|-------------|------------|
| **Hosts** | Individual IP addresses with all observed services | IP, ports, services, autonomous_system, location, operating_system |
| **Services** | Port-level service instances on a host | port, transport_protocol, service_name, banner, software, tls |
| **Certificates** | X.509 certificates observed in the wild | fingerprint, subject, issuer, validity, key_algorithm, ct_logs |

### Host Data Structure

```json
{
  "ip": "93.184.216.34",
  "services": [
    {
      "port": 443,
      "service_name": "HTTP",
      "transport_protocol": "TCP",
      "tls": {
        "version_selected": "TLSv1.3",
        "cipher_selected": "TLS_AES_256_GCM_SHA384",
        "certificates": {
          "leaf_fp_sha_256": "abc123...",
          "chain_fps_sha_256": ["def456...", "ghi789..."]
        }
      },
      "http": {
        "response": {
          "status_code": 200,
          "headers": {"server": "nginx/1.24.0"}
        }
      }
    }
  ],
  "autonomous_system": {
    "asn": 15133,
    "name": "EDGECAST",
    "bgp_prefix": "93.184.216.0/24"
  },
  "location": {
    "country_code": "US",
    "city": "Norwell"
  }
}
```

## Certificate Transparency Integration

Censys has one of the most comprehensive Certificate Transparency (CT) datasets, aggregating certificates from all major CT logs. This is critical for security monitoring:

| CT Capability | Description | Security Value |
|--------------|-------------|----------------|
| **Certificate inventory** | All certificates issued for a domain | Detect unauthorized certificate issuance |
| **Pre-certificate monitoring** | Certificates logged before issuance | Early warning of suspicious certificate requests |
| **Issuer analysis** | Track which CAs issue certificates for a domain | Detect CA compromise or policy violations |
| **Expiration tracking** | Monitor certificate lifetimes | Prevent service outages from expired certificates |
| **SAN enumeration** | Extract Subject Alternative Names | Discover subdomains and related infrastructure |
| **Historical certificates** | Archived expired and revoked certificates | Investigate past infrastructure configurations |

Certificate transparency data is particularly valuable for [EASM](@/glossary/easm.md) because it reveals infrastructure that may not be discoverable through port scanning alone. A certificate issued for `internal-staging.example.com` reveals the existence of that subdomain even if the server is not currently accessible.

## API Integration

Censys provides a RESTful Search API (v2) for programmatic access to its dataset:

```elixir
# Censys API client for Prismatic EASM
defmodule PrismaticPerimeter.Sources.Censys do
  @moduledoc "Censys Search API v2 integration for attack surface discovery"

  @base_url "https://search.censys.io/api/v2"

  @type host_result :: %{
    ip: String.t(),
    services: [service()],
    autonomous_system: map(),
    location: map(),
    last_updated: DateTime.t()
  }

  @doc "Search Censys hosts index"
  @spec search_hosts(String.t(), keyword()) :: {:ok, [host_result()]} | {:error, term()}
  def search_hosts(query, opts \\ []) do
    params = %{
      q: query,
      per_page: Keyword.get(opts, :per_page, 50),
      cursor: Keyword.get(opts, :cursor, nil)
    }

    case authenticated_request(:get, "/hosts/search", params) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, parse_host_results(body["result"]["hits"])}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  end

  @doc "Search for certificates matching a domain"
  @spec search_certificates(String.t()) :: {:ok, [map()]} | {:error, term()}
  def search_certificates(domain) do
    query = "parsed.names: #{domain}"

    case authenticated_request(:get, "/certificates/search", %{q: query}) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body["result"]["hits"]}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Search for hosts associated with a domain"
  @spec domain_search(String.t()) :: {:ok, [host_result()]} | {:error, term()}
  def domain_search(domain) do
    search_hosts("services.tls.certificates.leaf_data.names: #{domain}")
  end

  defp authenticated_request(method, path, params) do
    headers = [
      {"Authorization", "Basic #{Base.encode64("#{api_id()}:#{api_secret()}")}"},
      {"Accept", "application/json"}
    ]

    HTTPClient.request(method, "#{@base_url}#{path}", headers: headers, params: params)
  end

  defp api_id, do: Application.get_env(:prismatic_perimeter, :censys_api_id)
  defp api_secret, do: Application.get_env(:prismatic_perimeter, :censys_api_secret)
end
```

## Context in Prismatic

Censys serves as a complementary data source alongside [Shodan](@/glossary/shodan.md) in the Prismatic Perimeter module. The platform queries Censys for certificate data, host services, and autonomous system information during [attack surface](@/glossary/attack-surface.md) discovery. As required by the [Signal Plurality](@/glossary/signal-plurality.md) axiom, Censys findings corroborate or contradict Shodan data, providing the independent second signal needed for confident security assessments.

The integration leverages Censys's specific strengths in the multi-source discovery pipeline:

| Use Case | Censys Advantage | Pipeline Role |
|----------|-----------------|---------------|
| **Certificate discovery** | Deep CT integration, comprehensive cert database | Primary source for certificate-based asset discovery |
| **TLS assessment** | Detailed cipher suite and protocol analysis | Corroboration of Shodan TLS findings |
| **Subdomain enumeration** | SAN field extraction from certificates | Complementary to DNS-based enumeration |
| **Historical analysis** | Longitudinal data on host changes | [Time decay](@/glossary/time-decay.md) calibration |
| **ASN mapping** | Accurate autonomous system attribution | Organization boundary definition |

When Shodan and Censys agree on a finding (e.g., both detect an expired TLS certificate on the same host), the finding receives a high confidence score. When they disagree, the platform preserves both signals per the [Contradiction Preservation](@/glossary/contradiction-preservation.md) axiom and flags the finding for analyst review.

## Censys vs. Shodan Comparison

| Dimension | Censys | [Shodan](@/glossary/shodan.md) |
|-----------|--------|--------|
| **Origin** | Academic (University of Michigan) | Independent (John Matherly) |
| **Scan engine** | ZMap + ZGrab2 (open source) | Proprietary crawlers |
| **Certificate data** | Deep (CT log integration, full chain analysis) | Basic (certificate extraction only) |
| **ICS/SCADA** | Moderate coverage | Extensive (Modbus, S7, BACnet, EtherNet/IP) |
| **Data freshness** | Regular full-internet scans | Continuous crawling |
| **Query language** | Censys Search Language (structured) | Filter-based (key:value) |
| **Authentication** | API ID + Secret (HTTP Basic) | API key |
| **Historical data** | Yes (paid tiers) | Yes (paid tiers) |
| **Academic usage** | Free academic access program | Limited free tier |
| **Prismatic role** | Certificate corroboration, TLS assessment | Primary service/device discovery |

## API Tiers and Rate Limits

| Tier | Queries/Month | Results/Query | Features |
|------|--------------|---------------|----------|
| **Community** | 250 | 100 | Basic search, limited API |
| **Solo** | 25,000 | 1,000 | Full API, historical data |
| **Teams** | 250,000 | 10,000 | Team access, advanced analytics |
| **Enterprise** | Custom | Unlimited | Dedicated infrastructure, SLA |

The Prismatic Platform implements [rate limiting](@/glossary/rate-limiting.md) for Censys API calls using a sliding window algorithm calibrated to the subscription tier. Failed requests due to rate limiting are automatically retried with exponential backoff.

## Related Terms

- [Shodan](@/glossary/shodan.md) - Complementary internet scanning platform for service discovery
- [EASM](@/glossary/easm.md) - Attack surface management consuming Censys data
- [Signal Plurality](@/glossary/signal-plurality.md) - Axiom requiring Censys as corroborating source
- [Attack Surface](@/glossary/attack-surface.md) - External infrastructure Censys helps discover
- [GreyNoise](@/glossary/greynoise.md) - Noise classification complementing Censys findings
- [TLS](@/glossary/tls.md) - Certificate and protocol analysis from Censys scans
- [Risk Score](@/glossary/risk-score.md) - Ratings informed by Censys-validated findings
- [Rate Limiting](@/glossary/rate-limiting.md) - API quota management for Censys integration
- [Time Decay](@/glossary/time-decay.md) - Historical Censys data calibrated for recency
- [Contradiction Preservation](@/glossary/contradiction-preservation.md) - Handling Shodan/Censys disagreements

## See Also

- [Architecture](@/architecture/_index.md) - EASM data source architecture
- [Apps](@/apps/_index.md) - Prismatic Perimeter application
- [OSINT](@/osint/_index.md) - Open-source intelligence collection methodology

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)