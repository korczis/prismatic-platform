# Network Discovery Methodology Specification
## External Attack Surface Mapping (EASM) for Prismatic Platform

**Version**: 1.0.0
**Classification**: NETWORK INTELLIGENCE COMMANDER
**Authority**: OSINT Orchestration Core

---

## Executive Summary

Comprehensive network discovery and External Attack Surface Mapping (EASM) system designed for the Prismatic Platform. Implements advanced passive and active reconnaissance techniques for complete perimeter mapping, service enumeration, and cloud asset discovery.

---

## Architecture Overview

### System Components

```mermaid
graph TB
    subgraph "Network Discovery Orchestrator"
        NDO[Discovery Methodology<br/>Orchestrator]
    end

    subgraph "Passive Intelligence"
        DNS[Passive DNS<br/>Enumeration]
        CT[Certificate<br/>Transparency]
        WHOIS[WHOIS<br/>Intelligence]
        SE[Search Engine<br/>Discovery]
    end

    subgraph "Active Enumeration"
        PS[Port<br/>Scanning]
        SF[Service<br/>Fingerprinting]
        VS[Vulnerability<br/>Scanning]
        SH[Security Header<br/>Analysis]
    end

    subgraph "Cloud Detection"
        CD[Cloud<br/>Detector]
        SB[Storage Bucket<br/>Discovery]
        CDN[CDN<br/>Detection]
        IP[IP Range<br/>Mapping]
    end

    subgraph "Analysis & Scoring"
        PM[Perimeter<br/>Mapper]
        AS[Attack Surface<br/>Scorer]
        RG[Report<br/>Generator]
    end

    NDO --> DNS
    NDO --> CT
    NDO --> WHOIS
    NDO --> SE
    NDO --> PS
    NDO --> SF
    NDO --> CD

    DNS --> PM
    CT --> PM
    PS --> AS
    SF --> AS
    CD --> AS

    PM --> RG
    AS --> RG
```

---

## Core Methodologies

### 1. Passive DNS Enumeration

#### Techniques
- **Certificate Transparency Logs**: Mining CT logs for issued certificates
- **Passive DNS Databases**: Historical resolution data from SecurityTrails, PassiveTotal
- **Search Engine Dorking**: Google, Bing, DuckDuckGo advanced queries
- **WHOIS Correlation**: Registrant and infrastructure association

#### Implementation
```elixir
# Enumerate all subdomains passively
{:ok, subdomains} = PassiveDNS.enumerate_subdomains("example.com",
  sources: [:ct_logs, :pdns, :search_engines],
  historical: true
)

# Certificate transparency deep dive
{:ok, cert_data} = PassiveDNS.certificate_transparency_search("example.com",
  include_wildcards: true
)
```

#### Data Sources
- **crt.sh**: Certificate transparency aggregator
- **Google CT**: Google's transparency report
- **SecurityTrails**: Historical DNS data
- **PassiveTotal**: RiskIQ's passive DNS
- **CIRCL PDNS**: Luxembourg CERT database

---

### 2. Active Service Enumeration

#### Port Scanning Strategy
```elixir
# Progressive scanning approach
ports = case scan_depth do
  :quick -> [80, 443, 22, 21, 25]           # 5 ports
  :standard -> common_ports()                # 24 ports
  :deep -> 1..65535                         # All ports
end
```

#### Service Fingerprinting
- **Banner Grabbing**: Direct service identification via banners
- **Protocol Analysis**: Deep packet inspection for service detection
- **Technology Stack Detection**: Framework and library identification
- **Behavioral Analysis**: Response timing and error patterns

#### Vulnerability Detection
- Version-based vulnerability mapping
- Security misconfiguration detection
- Outdated software identification
- Default credential checking (with authorization)

---

### 3. Cloud Infrastructure Detection

#### Provider Detection Matrix

| Provider | DNS Patterns | IP Ranges | Services |
|----------|-------------|-----------|----------|
| **AWS** | *.amazonaws.com, *.cloudfront.net | 52.0.0.0/8, 54.0.0.0/8 | S3, EC2, CloudFront, API Gateway |
| **Azure** | *.azurewebsites.net, *.blob.core.windows.net | 13.0.0.0/8, 20.0.0.0/8 | Blob Storage, App Service, SQL DB |
| **GCP** | *.googleapis.com, *.appspot.com | 34.0.0.0/8, 35.0.0.0/8 | Cloud Storage, App Engine, Cloud Run |
| **CloudFlare** | *.cloudflare.com, *.cloudflaressl.com | Multiple | CDN, WAF, DNS |

#### Storage Bucket Discovery
```elixir
# Automated bucket permutation and checking
{:ok, buckets} = CloudDetector.discover_storage_buckets("example.com",
  providers: [:aws, :azure, :gcp],
  permutations: true  # Generate variations
)
```

#### CDN Detection
- Header analysis (CF-Ray, X-Amz-Cf-Id)
- DNS pattern matching
- Cache behavior analysis
- Origin server detection

---

## Perimeter Mapping Workflows

### Phase 1: Discovery Pipeline

```elixir
defmodule PerimeterMapping do
  def execute_discovery(target) do
    # 1. Passive reconnaissance (no target interaction)
    passive_results = %{
      subdomains: PassiveDNS.enumerate_subdomains(target),
      certificates: PassiveDNS.certificate_transparency_search(target),
      cloud_assets: CloudDetector.detect_cloud_assets(target),
      whois_data: PassiveDNS.whois_intelligence(target)
    }

    # 2. Active enumeration (with rate limiting)
    active_results = %{
      port_scan: ActiveScanner.scan_ports(passive_results.subdomains),
      services: ServiceFingerprint.detect_technologies(passive_results.subdomains),
      headers: ActiveScanner.analyze_security_headers(passive_results.subdomains)
    }

    # 3. Correlation and enrichment
    correlated = correlate_findings(passive_results, active_results)

    # 4. Attack surface scoring
    score = calculate_attack_surface_score(correlated)

    # 5. Report generation
    generate_easm_report(target, correlated, score)
  end
end
```

### Phase 2: Continuous Monitoring

```elixir
defmodule ContinuousEASM do
  use GenServer

  def monitor(domain, interval \\ :timer.hours(24)) do
    schedule_discovery(domain, interval)
    track_changes(domain)
    alert_on_new_exposures(domain)
  end

  defp detect_changes(old_surface, new_surface) do
    %{
      new_subdomains: MapSet.difference(new_surface.subdomains, old_surface.subdomains),
      new_services: detect_new_services(old_surface.services, new_surface.services),
      new_vulnerabilities: detect_new_vulnerabilities(old_surface, new_surface),
      removed_assets: MapSet.difference(old_surface.assets, new_surface.assets)
    }
  end
end
```

---

## Attack Surface Scoring

### Risk Calculation Formula

```elixir
defmodule AttackSurfaceScorer do
  def calculate_score(discovery_result) do
    base_score = length(discovery_result.services) * 10

    vulnerability_score = discovery_result.vulnerabilities
    |> Enum.map(&vulnerability_weight/1)
    |> Enum.sum()

    exposure_score = calculate_exposure_score(discovery_result)
    cloud_score = calculate_cloud_exposure(discovery_result)

    total_score = min(100, base_score + vulnerability_score + exposure_score + cloud_score)

    %{
      total_score: total_score,
      exposure_level: determine_level(total_score),
      breakdown: %{
        services: base_score,
        vulnerabilities: vulnerability_score,
        exposure: exposure_score,
        cloud: cloud_score
      }
    }
  end

  defp determine_level(score) do
    cond do
      score >= 80 -> :critical
      score >= 60 -> :high
      score >= 40 -> :medium
      true -> :low
    end
  end
end
```

### Risk Factors

| Factor | Weight | Description |
|--------|--------|-------------|
| **Exposed Admin Panels** | 25 | Admin/management interfaces accessible |
| **Database Services** | 20 | Direct database access (MySQL, PostgreSQL) |
| **Unencrypted Services** | 15 | HTTP, FTP, Telnet exposed |
| **Outdated Software** | 15 | Known vulnerable versions |
| **Missing Security Headers** | 10 | No HSTS, CSP, X-Frame-Options |
| **Public Cloud Storage** | 20 | Accessible S3/Azure/GCS buckets |
| **Development/Staging** | 10 | Non-production environments exposed |

---

## Integration with Prismatic OSINT

### Data Flow Integration

```elixir
defmodule PrismaticOsintNetwork.Integration do
  alias PrismaticOsintCore.Pipeline
  alias PrismaticOsintCore.Storage

  def integrate_discovery_results(discovery_result) do
    # Store in OSINT finding format
    finding = %Finding{
      source: "network_discovery",
      type: :infrastructure,
      severity: map_exposure_to_severity(discovery_result.attack_surface.exposure_level),
      data: discovery_result,
      metadata: %{
        discovered_at: DateTime.utc_now(),
        discovery_method: :easm
      }
    }

    Storage.store_finding(finding)

    # Trigger downstream analysis
    Pipeline.trigger(:entity_correlation, finding)
    Pipeline.trigger(:risk_assessment, finding)
  end
end
```

### Event Broadcasting

```elixir
defmodule NetworkDiscoveryEvents do
  def broadcast_discovery(result) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "osint:network_discovery",
      {:discovery_complete, result}
    )

    # Specific events for critical findings
    if result.attack_surface.exposure_level == :critical do
      broadcast_critical_exposure(result)
    end
  end
end
```

---

## Rate Limiting & Ethics

### Scanning Ethics
- **Authorization**: Only scan authorized targets
- **Rate Limiting**: Configurable delays between requests
- **User-Agent**: Identify scanner properly
- **Robots.txt**: Respect exclusion rules
- **Abuse Contacts**: Maintain abuse contact database

### Rate Limiting Configuration
```elixir
config :prismatic_osint_network,
  rate_limits: %{
    dns_queries: {100, :per_second},
    port_scans: {10, :per_second},
    http_requests: {5, :per_second},
    ct_queries: {1, :per_second}
  }
```

---

## Performance Optimization

### Concurrency Strategy
```elixir
# Parallel subdomain resolution
subdomains
|> Task.async_stream(&resolve_subdomain/1,
    max_concurrency: 50,
    timeout: 5_000
)

# Batched port scanning
hosts
|> Enum.chunk_every(10)
|> Enum.map(&scan_batch/1)
```

### Caching Strategy
- DNS results: 24-hour cache
- Service fingerprints: 7-day cache
- Cloud detection: 12-hour cache
- Vulnerability data: 1-hour cache

---

## Monitoring & Metrics

### Key Performance Indicators
- Discovery completion rate
- Average scan duration
- Services discovered per target
- Cloud assets identified
- False positive rate

### Telemetry Events
```elixir
:telemetry.execute(
  [:prismatic, :network_discovery, :complete],
  %{duration: duration, services_found: count},
  %{target: target, scan_type: scan_type}
)
```

---

## Security Considerations

### Data Protection
- Encrypt discovery results at rest
- Sanitize sensitive data in logs
- Access control for scanning capabilities
- Audit trail for all discoveries

### Operational Security
- Rotate scanning source IPs
- Implement circuit breakers
- Monitor for scanning detection
- Maintain blocklist for protected ranges

---

## Future Enhancements

### Planned Features
1. **IPv6 Support**: Full IPv6 scanning capabilities
2. **API Discovery**: GraphQL/REST API endpoint enumeration
3. **WebSocket Detection**: Real-time service detection
4. **IoT Device Discovery**: Specialized IoT fingerprinting
5. **Container Discovery**: Docker/Kubernetes detection
6. **Mesh Network Mapping**: Service mesh topology

### Research Areas
- Machine learning for service classification
- Behavioral analysis for honeypot detection
- Advanced evasion techniques (with authorization)
- Distributed scanning coordination

---

## Conclusion

This comprehensive network discovery methodology provides Prismatic Platform with enterprise-grade External Attack Surface Mapping capabilities. The modular architecture allows for easy extension while maintaining ethical scanning practices and performance optimization.

The integration with the broader OSINT ecosystem enables correlation of network intelligence with other data sources, providing a complete picture of an organization's digital footprint and exposure.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
