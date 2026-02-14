+++
title = "RIPEstat"
weight = 38
[extra]
category = "global"
type = "ip"
module = "Ripestat"
description = "Authoritative RIPE NCC data and statistics service for Internet number resources and routing analysis"
has_api = true
url = "https://stat.ripe.net"
rate_limit = "No strict limit; fair use policy, 1000 req/day recommended"
capabilities = ["IP Prefix Information", "ASN Analysis", "BGP Routing Data", "Geolocation", "Abuse Contact Lookup", "Network History", "Peering Information", "RPKI Validation", "RIR Allocation Data", "Looking Glass"]
+++

## Overview

RIPEstat is the official data analysis and statistics service of RIPE NCC (Reseaux IP Europeens Network Coordination Centre), one of the five Regional Internet Registries (RIRs) responsible for allocating and registering Internet number resources in Europe, the Middle East, and Central Asia. RIPEstat provides authoritative data about IP prefixes, Autonomous System Numbers (ASNs), BGP routing, abuse contacts, and network ownership.

Unlike commercial IP intelligence services, RIPEstat data is authoritative -- it comes directly from the [registry](@/glossary/registry-otp.md) responsible for allocating the IP resources. This makes it the definitive source for network ownership verification, BGP routing analysis, and abuse contact resolution in the RIPE service region. The data extends globally through partnerships with other RIRs (ARIN, APNIC, AfriNIC, LACNIC).

Within the Prismatic Platform, RIPEstat provides authoritative network intelligence for the [Prismatic Perimeter](@/apps/prismatic-perimeter.md) [EASM](@/glossary/easm.md) module, validating IP ownership and routing data that commercial sources may have less accurately.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **IP Prefix Info** | Prefix holder, allocation date, RIR, status |
| **ASN Overview** | AS holder name, country, registration date |
| **BGP Routing** | Current and historical BGP announcements |
| **Abuse Contact** | Authoritative abuse contact for any IP prefix |
| **Geolocation** | Country-level geolocation from RIR data |
| **RPKI** | Route origin validation status (valid/invalid/unknown) |
| **Peering** | ASN peering relationships and upstreams |
| **Visibility** | Global BGP visibility from route collectors |
| **Allocations** | IANA and RIR allocation history |
| **Looking Glass** | Real-time BGP route lookups from RIPE collectors |

### Data Sources

RIPEstat aggregates data from:
- RIPE Database (official registry)
- RIS (Routing Information Service) route collectors
- RPKI repositories
- Other RIR databases (ARIN, APNIC, etc.)
- BGP data from 600+ peering points

## Integration with Prismatic

RIPEstat provides authoritative network data for the Prismatic Platform, validating and enriching IP intelligence from commercial sources.

```elixir
# Get prefix overview (who owns this IP range?)
{:ok, prefix} = RipeStat.prefix_overview("93.184.216.0/24")
# => %{
#   prefix: "93.184.216.0/24",
#   asn: 15133,
#   holder: "Edgecast Inc.",
#   block: %{resource: "93.184.216.0/24", name: "EDGECAST-NETBLK-03"},
#   is_less_specific: false,
#   announced: true,
#   type: "allocation",
#   rir: "RIPE NCC"
# }

# Get ASN overview
{:ok, asn} = RipeStat.asn_overview("AS13335")
# => %{
#   asn: 13335,
#   holder: "CLOUDFLARENET - Cloudflare, Inc.",
#   country: "US",
#   announced: true,
#   registration_date: "2010-07-14",
#   rir: "arin"
# }

# Get abuse contact for an IP
{:ok, abuse} = RipeStat.abuse_contact("1.2.3.4")
# => %{abuse_contacts: ["abuse@example.com"], authoritative_rir: "ripe"}

# Get BGP routing state
{:ok, routing} = RipeStat.routing_status("93.184.216.0/24")

# Get RPKI validation status
{:ok, rpki} = RipeStat.rpki_validation("AS13335", "1.1.1.0/24")
# => %{status: "valid", description: "Route is covered by a valid ROA"}

# Get prefix history (routing changes over time)
{:ok, history} = RipeStat.prefix_routing_history("93.184.216.0/24",
  starttime: "2023-01-01", endtime: "2024-12-31")

# Get ASN peering information
{:ok, peers} = RipeStat.asn_neighbours("AS13335")

# Lookup allocation history
{:ok, allocation} = RipeStat.rir_stats_country("CZ")
```

### Network Ownership Verification Pipeline

```elixir
defmodule PrismaticPerimeter.Discovery.NetworkOwnership do
  @moduledoc """
  Verifies network ownership using authoritative RIPEstat data,
  cross-referenced with IPInfo for comprehensive network intelligence.
  """

  def verify_ownership(ip_address) do
    with {:ok, ripe} <- RipeStat.prefix_overview(ip_address),
         {:ok, abuse} <- RipeStat.abuse_contact(ip_address),
         {:ok, rpki} <- RipeStat.rpki_validation(ripe.asn, ripe.prefix),
         {:ok, ipinfo} <- IpInfo.lookup(ip_address) do
      {:ok, %{
        ip: ip_address,
        authoritative_owner: ripe.holder,
        asn: ripe.asn,
        prefix: ripe.prefix,
        rir: ripe.rir,
        rpki_status: rpki.status,
        abuse_contact: abuse.abuse_contacts,
        commercial_owner: ipinfo[:company][:name],
        ownership_match: verify_match(ripe, ipinfo),
        routing_security: assess_routing_security(rpki)
      }}
    end
  end
end
```

## Rate Limits and Access

| Aspect | Details |
|--------|---------|
| **Authentication** | None required for most endpoints |
| **Rate Limit** | Fair use; 1,000 requests/day recommended |
| **Data Format** | JSON |
| **Cost** | Completely free |
| **Source ID** | Set `sourceapp=YourApp` header for attribution |

### Best Practices
- Include `sourceapp` parameter for RIPE NCC usage tracking
- Cache results aggressively (registry data changes infrequently)
- Use the data API v2 endpoints for structured JSON output
- Respect fair use limits even though no strict enforcement exists

## Use Cases

### Network Ownership Verification
- Authoritatively verify IP prefix ownership for [Perimeter](@/apps/prismatic-perimeter.md) asset attribution
- Validate ASN ownership claims from commercial sources
- Cross-reference with [IPInfo](@/osint/ipinfo.md) for multi-source verification

### Routing Security Assessment
- Validate RPKI deployment for organizational prefixes
- Detect BGP route anomalies and potential hijacks
- Monitor routing changes for critical infrastructure

### Abuse Management
- Look up authoritative abuse contacts for reporting
- Cross-reference abuse contacts with [AbuseIPDB](@/osint/abuseipdb.md) reports
- Identify responsible parties for network ranges

## Related Sources

- [IPInfo](@/osint/ipinfo.md) - Commercial IP geolocation and ASN data
- [MaxMind](@/osint/maxmind.md) - GeoIP databases for offline geolocation
- [AbuseIPDB](@/osint/abuseipdb.md) - Community IP abuse reporting
- [Shodan](@/osint/shodan.md) - Internet device scanning per ASN
- [Censys](@/osint/censys.md) - Internet scanning with ASN-level analysis
