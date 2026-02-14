+++
title = "MaxMind GeoIP"
weight = 63
[extra]
category = "global"
type = "ip"
module = "MaxMind"
description = "IP geolocation and risk scoring with GeoIP2 and minFraud databases"
has_api = true
url = "https://maxmind.com"
rate_limit = "Plan-dependent, database downloads available"
capabilities = ["IP Geolocation", "ASN Lookup", "Anonymous IP Detection", "Risk Scoring", "Connection Type", "Domain Resolution"]
+++

## Overview

MaxMind provides the industry-standard GeoIP databases for IP address geolocation, ASN identification, and anonymous network detection. The GeoIP2 databases map IP addresses to geographic locations, ISPs, organizations, and connection types. The minFraud service provides real-time fraud risk scoring. MaxMind data is used across the platform for enriching IP-based intelligence with location and network context.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Geolocation** | Country, city, postal code, coordinates |
| **ASN** | Autonomous system number and organization |
| **ISP** | Internet service provider identification |
| **Connection Type** | Broadband, cellular, satellite, enterprise |
| **Anonymous IPs** | VPN, proxy, Tor exit node detection |
| **Domain** | Associated domain for the IP block |
| **[Risk Score](@/glossary/risk-score.md)** | Fraud risk assessment (minFraud) |

## Use Cases

### Intelligence Enrichment
- Geolocate IP addresses from [OSINT](@/glossary/osint.md) findings
- Identify ISP and hosting provider
- Detect VPN/proxy/Tor usage
- Map network topology by geography

### Threat Analysis
- Geographic distribution of attack sources
- ISP concentration in attack traffic
- Anonymous network usage patterns
- Connection type correlation with threat types

### Compliance
- Geographic jurisdiction determination
- Data residency verification
- Export control IP screening
- Regional access policy enforcement

## Integration

```elixir
# Geolocate IP address
{:ok, location} = MaxMind.geolocate("1.2.3.4")
# => %{country: "CZ", city: "Prague", lat: 50.0755, lon: 14.4378}

# ASN lookup
{:ok, asn} = MaxMind.asn("1.2.3.4")
# => %{asn: 47232, organization: "Example ISP"}

# Check for anonymous IP
{:ok, anon} = MaxMind.is_anonymous?("1.2.3.4")
# => %{vpn: false, tor: false, proxy: false}
```

## Related Sources

- [IPInfo](/osint/ipinfo/) - IP geolocation and ASN data
- [Shodan](/osint/shodan/) - IP-level service discovery
- [AbuseIPDB](/osint/abuseipdb/) - IP reputation
- [GreyNoise](/osint/greynoise/) - Scanner identification
- [ONYPHE](/osint/onyphe/) - French cyber defense search
