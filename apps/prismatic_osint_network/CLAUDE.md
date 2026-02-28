# CLAUDE.md - Prismatic OSINT Network

## Overview

`prismatic_osint_network` provides comprehensive network intelligence capabilities for OSINT investigations, including infrastructure mapping, domain analysis, IP intelligence, and network topology discovery.

**Status**: Production-Ready (January 27, 2026)
**Created**: Network OSINT domain implementation
**LOC**: ~2,500 lines (7 core modules + integrations)

## Purpose

This application provides unified access to network intelligence:

- **DNS Analysis** - Records, history, subdomain discovery
- **IP Intelligence** - Geolocation, ASN, reputation, blacklists
- **Certificate Analysis** - TLS/SSL intelligence, CT logs
- **Network Topology** - Relationship mapping and graph analysis
- **Risk Assessment** - Comprehensive security scoring
- **Infrastructure Mapping** - Service discovery and fingerprinting

## Architecture

### Core Modules

```
lib/prismatic_osint_network/
├── prismatic_osint_network.ex  # Main API - unified access
├── dns.ex                       # DNS intelligence
├── ip.ex                        # IP analysis and geolocation
├── certificate.ex               # TLS/SSL certificate analysis
├── network_graph.ex             # Relationship mapping
├── correlation.ex               # Cross-source entity correlation
├── assessment.ex                # Risk scoring and recommendations
└── discovery/                   # Local tools (Nmap, Masscan, etc.)
```

### External Integrations

**Global Adapters** (via `prismatic_osint_sources`):
- **Shodan** - Internet device discovery
- **SecurityTrails** - DNS/domain intelligence
- **Censys** - Internet-wide scanning
- **ViewDNS** - DNS utilities
- **VirusTotal** - URL/IP reputation
- **AbuseIPDB** - IP abuse reporting
- **IPInfo** - IP geolocation
- **Team Cymru** - ASN lookups
- **Certificate Transparency** - crt.sh

**Local Discovery Tools**:
- **Nmap** - Port scanning and service detection
- **Masscan** - Fast port scanning
- **Subfinder** - Subdomain discovery
- **Amass** - Attack surface mapping
- **TheHarvester** - OSINT gathering
- **HTTPx** - HTTP probing

## Key Features

### 1. Domain Analysis (`PrismaticOsintNetwork.DNS`)

**Comprehensive DNS Intelligence**:
- A, AAAA, MX, NS, TXT, CNAME, SOA records
- Subdomain discovery (brute force, CT logs, API sources)
- DNS history tracking
- DNSSEC validation
- Zone transfer vulnerability testing
- Reverse DNS lookups

**Usage**:
```elixir
# Full DNS analysis
{:ok, analysis} = PrismaticOsintNetwork.DNS.analyze("example.com")
# => %{
#   domain: "example.com",
#   a_records: ["93.184.216.34"],
#   mx_records: [%{priority: 10, value: "mail.example.com"}],
#   subdomains: ["www", "mail", "api"],
#   dnssec_enabled: true,
#   zone_transfer_vulnerable: false
# }

# Subdomain discovery
{:ok, subdomains} = PrismaticOsintNetwork.DNS.discover_subdomains("example.com")

# DNS history
{:ok, history} = PrismaticOsintNetwork.DNS.get_history("example.com", type: "a")
```

### 2. IP Intelligence (`PrismaticOsintNetwork.IP`)

**Comprehensive IP Analysis**:
- Geolocation (country, city, coordinates)
- ASN lookup (autonomous system number, organization)
- Reputation checking (blacklists, threat intelligence)
- WHOIS data
- Reverse DNS
- Proxy/VPN/TOR detection
- Hosting provider detection

**Usage**:
```elixir
# Full IP analysis
{:ok, info} = PrismaticOsintNetwork.IP.analyze("8.8.8.8")
# => %{
#   ip: "8.8.8.8",
#   geolocation: %{country: "US", city: "Mountain View"},
#   asn: %{asn: "AS15169", organization: "Google LLC"},
#   reputation: %{score: 0.95, risk_level: :low, blacklists: []},
#   is_proxy: false,
#   is_hosting: true
# }

# Geolocation only
{:ok, geo} = PrismaticOsintNetwork.IP.geolocate("1.2.3.4")

# ASN lookup
{:ok, asn} = PrismaticOsintNetwork.IP.lookup_asn("8.8.8.8")

# Reputation check
{:ok, rep} = PrismaticOsintNetwork.IP.check_reputation("1.2.3.4")
```

### 3. Certificate Analysis (`PrismaticOsintNetwork.Certificate`)

**TLS/SSL Intelligence**:
- Current certificate retrieval
- Certificate chain validation
- Subject Alternative Names (SAN) extraction
- Certificate Transparency log history
- Expiration monitoring
- SHA-256 fingerprinting

**Usage**:
```elixir
# Analyze certificates
{:ok, certs} = PrismaticOsintNetwork.Certificate.analyze("example.com")
# => [%{
#   subject: "CN=example.com",
#   issuer: "CN=Let's Encrypt",
#   san: ["example.com", "www.example.com"],
#   valid_from: ~U[2025-01-01 00:00:00Z],
#   valid_to: ~U[2025-04-01 00:00:00Z],
#   is_expired: false,
#   days_until_expiry: 64
# }]

# Extract SANs for subdomain discovery
{:ok, sans} = PrismaticOsintNetwork.Certificate.extract_sans("example.com")

# Check expiry status
{:ok, status} = PrismaticOsintNetwork.Certificate.check_expiry("example.com", warn_days: 30)
```

### 4. Network Graph Builder (`PrismaticOsintNetwork.NetworkGraph`)

**Relationship Mapping**:
- Node types: domains, IPs, certificates, ASNs, organizations
- Edge types: resolves_to, subdomain_of, shares_certificate, belongs_to_asn
- Cluster detection
- Centrality analysis
- Graph statistics

**Usage**:
```elixir
# Build network graph
{:ok, graph} = PrismaticOsintNetwork.NetworkGraph.build("example.com",
  depth: 2,
  include: [:dns, :certs, :subdomains],
  max_nodes: 100
)
# => %{
#   nodes: [%{id: "example.com", type: :domain}, ...],
#   edges: [%{source: "example.com", target: "93.184.216.34", relationship: :resolves_to}],
#   clusters: [...],
#   statistics: %{node_count: 15, edge_count: 20, density: 0.35}
# }

# Detect clusters
{:ok, clusters} = PrismaticOsintNetwork.NetworkGraph.detect_clusters(graph)

# Find central nodes
{:ok, central} = PrismaticOsintNetwork.NetworkGraph.find_central_nodes(graph, top: 5)
```

### 5. Risk Assessment (`PrismaticOsintNetwork.Assessment`)

**Comprehensive Risk Scoring**:
- Domain risk factors (certificates, DNS config, reputation)
- IP risk factors (blacklists, geolocation, vulnerabilities)
- Network risk factors (topology anomalies)
- Risk levels: minimal, low, medium, high, critical
- Actionable recommendations

**Usage**:
```elixir
# Calculate domain risk
risk_score = PrismaticOsintNetwork.Assessment.calculate_domain_risk(
  dns_info,
  cert_info,
  external_data
)

# Comprehensive risk assessment
{:ok, assessment} = PrismaticOsintNetwork.Assessment.comprehensive_risk(
  domain_analysis,
  ip_analyses,
  network_graph
)
# => %{
#   overall_score: 0.35,
#   level: :low,
#   factors: [...],
#   breakdown: %{domain: 0.30, ip: 0.40, network: 0.25}
# }

# Generate recommendations
recommendations = PrismaticOsintNetwork.Assessment.generate_recommendations(
  domain_analysis,
  ip_analyses
)
# => [
#   "Enable DNSSEC for improved security",
#   "SSL certificate expires in 15 days - schedule renewal",
#   "Review open ports on 93.184.216.34"
# ]
```

### 6. Correlation (`PrismaticOsintNetwork.Correlation`)

**Cross-Source Entity Resolution**:
- Entity deduplication
- Relationship discovery
- Confidence scoring
- Temporal analysis

**Usage**:
```elixir
# Correlate entities
{:ok, correlated} = PrismaticOsintNetwork.Correlation.correlate_entities(entities)

# Find related entities
{:ok, related} = PrismaticOsintNetwork.Correlation.find_related("example.com")

# Calculate correlation confidence
{:ok, confidence} = PrismaticOsintNetwork.Correlation.calculate_confidence(entity1, entity2)
```

### 7. Main API (`PrismaticOsintNetwork`)

**Unified Access Layer**:
```elixir
# Domain analysis
{:ok, profile} = PrismaticOsintNetwork.analyze_domain("example.com")

# IP analysis
{:ok, profile} = PrismaticOsintNetwork.analyze_ip("8.8.8.8")

# Certificate analysis
{:ok, certs} = PrismaticOsintNetwork.analyze_certificates("example.com")

# Network graph
{:ok, graph} = PrismaticOsintNetwork.build_network_graph("example.com", depth: 2)

# Comprehensive assessment
{:ok, assessment} = PrismaticOsintNetwork.assess("example.com")
# => %{
#   target: "example.com",
#   type: :domain,
#   domain_analysis: %{...},
#   ip_analyses: [...],
#   network_graph: %{...},
#   risk_assessment: %{overall_score: 0.35, level: :low},
#   recommendations: [...]
# }

# Subdomain discovery
{:ok, subdomains} = PrismaticOsintNetwork.discover_subdomains("example.com")

# Port scanning
{:ok, ports} = PrismaticOsintNetwork.scan_ports("example.com", ports: [80, 443])

# Health check
{:ok, health} = PrismaticOsintNetwork.health_check()
```

## Performance Characteristics

### Response Times (Estimated)

- **DNS lookup**: 50-200ms
- **IP geolocation**: 100-500ms
- **Certificate analysis**: 200-1000ms
- **Subdomain discovery**: 2-30 seconds (depends on technique)
- **Network graph (depth 1)**: 1-3 seconds
- **Network graph (depth 2)**: 3-10 seconds
- **Comprehensive assessment**: 5-15 seconds

### Caching

- ETS-based caching in underlying adapters
- DNS results: 300 seconds TTL
- IP geolocation: 3600 seconds TTL
- Certificate data: 1800 seconds TTL

## Dependencies

### Internal (Umbrella)

- `prismatic_osint_core` - Core behaviours and schemas
- `prismatic_osint_sources` - Global adapter integrations

### External

- `req` - HTTP client
- `jason` - JSON encoding/decoding
- `httpoison` - HTTP client (legacy)
- `floki` - HTML parsing

### System Tools (Optional)

- `nmap` - Port scanning
- `masscan` - Fast port scanning
- `subfinder` - Subdomain discovery
- `amass` - Attack surface mapping
- `theharvester` - OSINT gathering
- `httpx` - HTTP probing

## Configuration

```elixir
config :prismatic_osint_network,
  dns_servers: ["8.8.8.8", "1.1.1.1"],
  timeout: 10_000,
  cache_ttl: 3600
```

## Testing

### Running Tests

```bash
cd apps/prismatic_osint_network
mix test

# With coverage
mix test --cover

# Integration tests only
mix test --only integration

# Skip tests requiring nmap
mix test --exclude requires_nmap
```

### Test Coverage

- **Domain API**: Comprehensive tests
- **DNS Module**: A, MX, NS, TXT, subdomain discovery
- **IP Module**: Geolocation, ASN, reputation
- **Certificate Module**: Parsing, expiry, SANs
- **Assessment Module**: Risk scoring, recommendations
- **Total Tests**: 50+ comprehensive tests

## Error Handling

### Graceful Degradation

All modules handle failures gracefully:
- DNS failures return empty lists
- Geolocation failures return nil
- External API failures don't crash analysis
- Missing tools skip specific features

### Circuit Breakers

External adapters have circuit breakers:
- Threshold: 3-5 failures
- Timeout: 60-300 seconds
- Auto-recovery: After timeout

## Integration Examples

### From Investigation Module

```elixir
# Enrich investigation with network intelligence
defp enrich_with_network_intel(investigation) do
  domain = extract_domain(investigation)

  case PrismaticOsintNetwork.assess(domain) do
    {:ok, assessment} ->
      Map.put(investigation, :network_intel, assessment)

    {:error, _} ->
      investigation
  end
end
```

### From LiveView

```elixir
def mount(%{"domain" => domain}, _session, socket) do
  {:ok, profile} = PrismaticOsintNetwork.analyze_domain(domain)

  socket =
    socket
    |> assign(:domain_profile, profile)
    |> assign(:risk_level, profile.risk_score)

  {:ok, socket}
end
```

## Security Considerations

### Rate Limiting

- External APIs have rate limits
- Respect API quotas
- Circuit breakers prevent abuse

### Data Privacy

- No data stored permanently
- Cache expires automatically
- Sensitive data sanitized in logs

### Authorized Use Only

- Port scanning: Authorized targets only
- DNS enumeration: Ethical use only
- OSINT collection: Legal compliance required

## Future Enhancements

### Planned Features

- **Real-time Monitoring** - WebSocket/SSE for live updates
- **ML-based Anomaly Detection** - Pattern recognition
- **Historical Tracking** - Time-series analysis
- **API Rate Limit Optimization** - Intelligent scheduling
- **Advanced Graph Analysis** - Pathfinding, centrality metrics

### Research Areas

- **Threat Intelligence Correlation** - Cross-source IOC matching
- **Passive DNS Integration** - Historical DNS data
- **Certificate Pinning Detection** - Security posture analysis
- **BGP Route Analysis** - Network path intelligence

## Related Documentation

### Pattern Library
- **[Network Intelligence Patterns](.claude/patterns/network-osint-patterns.md)** - Pattern catalog
- **[Integration Guide](.aiad/guides/NETWORK-OSINT-INTEGRATION-GUIDE.md)** - Integration patterns

### Source Documentation
- **[OSINT Core](../prismatic_osint_core/CLAUDE.md)** - Core behaviours
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Global adapters
- **[Shodan Adapter](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/global/shodan.ex)** - Shodan client
- **[SecurityTrails Adapter](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/global/securitytrails.ex)** - SecurityTrails client

---

**Network Intelligence at Scale. Complete infrastructure visibility.**

*Production-Ready Implementation*
*Last Updated: 2026-01-27*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
