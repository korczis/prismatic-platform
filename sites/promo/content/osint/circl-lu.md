+++
title = "CIRCL"
weight = 56
[extra]
category = "global"
type = "threat"
module = "Circl"
description = "Luxembourg CERT - MISP, passive DNS, passive SSL, and threat sharing"
has_api = true
url = "https://circl.lu"
rate_limit = "API key required, community access available"
capabilities = ["Passive DNS", "Passive SSL", "MISP Integration", "Threat Sharing", "BGP Ranking", "Hash Lookup"]
+++

## Overview

CIRCL (Computer [Incident Response](@/glossary/incident-response.md) Center Luxembourg) operates several open-source intelligence services widely used by the security community. Its passive DNS and passive SSL databases contain billions of historical records collected from DNS resolution and SSL certificate observations. CIRCL also develops and hosts MISP (Malware Information Sharing Platform), the de facto standard for structured [threat intelligence](@/glossary/threat-intelligence.md) sharing.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Passive DNS** | Historical DNS resolution records |
| **Passive SSL** | SSL certificate observations over time |
| **MISP** | Structured threat intelligence events and indicators |
| **BGP Ranking** | ASN reputation scoring based on malicious activity |
| **Hash Lookups** | Known malware hash database (hashlookup.circl.lu) |
| **[CVE](@/glossary/cve.md) Search** | CVE vulnerability database with CPE matching |

## Use Cases

### Threat Intelligence
- Query passive DNS for historical domain-to-IP mappings
- Track SSL certificate changes and anomalies
- Share and consume structured threat intelligence via MISP
- Assess network reputation through BGP ranking

### Infrastructure Investigation
- Trace domain resolution history for attribution
- Identify certificate reuse across infrastructure
- Map hosting changes over time
- Correlate infrastructure with known threat indicators

### Vulnerability Management
- Search CVEs by product and version (CPE)
- Correlate discovered services with known vulnerabilities
- Track vulnerability disclosure timelines
- Integrate CVE data with asset inventory

## Integration

```elixir
# Passive DNS lookup
{:ok, records} = Circl.passive_dns("example.com")

# Passive SSL query
{:ok, certs} = Circl.passive_ssl("1.2.3.4")

# Hash lookup
{:ok, result} = Circl.hash_lookup("sha256_hash_here")

# BGP ranking for ASN
{:ok, ranking} = Circl.bgp_ranking("AS12345")
```

## Related Sources

- [VirusTotal](/osint/virustotal/) - Multi-engine threat analysis
- [AlienVault OTX](/osint/alienvault-otx/) - Open threat exchange
- [ThreatFox](/osint/threatfox/) - IOC sharing platform
- [SecurityTrails](/osint/securitytrails/) - DNS history
- [crt.sh](/osint/crtsh/) - [Certificate transparency](@/glossary/certificate-transparency.md)
