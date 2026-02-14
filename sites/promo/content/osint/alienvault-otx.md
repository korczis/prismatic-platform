+++
title = "AlienVault OTX"
weight = 32
[extra]
icon = "shield"
color = "cyan"
category = "global"
type = "threat"
module = "AlienVaultOtx"
source_type = "threat"
description = "AlienVault Open Threat Exchange - community-driven threat intelligence with IOC sharing"
has_api = true
url = "https://otx.alienvault.com"
rate_limit = "Free, 10,000 req/hr with API key"
capabilities = ["IOC Lookup", "Pulse Subscriptions", "IP Reputation", "Domain Analysis", "File Hash Analysis", "Threat Correlation"]
+++

## Overview

AlienVault OTX (Open Threat Exchange) is one of the world's largest open [threat intelligence](@/glossary/threat-intelligence.md) communities, with over 200,000 participants sharing indicators of compromise (IOCs) in near-real-time. Now part of AT&T Cybersecurity, OTX provides community-curated "pulses" -- collections of IOCs related to specific threats, campaigns, or threat actors. Each pulse contains multiple indicator types including IPs, domains, URLs, file hashes, and email addresses.

For threat intelligence analysts, OTX provides crowdsourced context around indicators that would otherwise be isolated data points. When investigating a suspicious IP or domain, OTX reveals whether it has been associated with known threat campaigns by the security community.

## Key Features

- Community-curated threat pulses with narrative context and IOCs
- Multi-type indicator support (IP, domain, URL, hash, email, [CVE](@/glossary/cve.md))
- Real-time pulse subscriptions for automated threat feed integration
- Bidirectional sharing enabling both consumption and contribution

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Pulses** | Curated threat reports with grouped indicators |
| **IP Indicators** | Malicious IPs with reputation scores and activity history |
| **Domain Indicators** | Malicious domains with [WHOIS](@/glossary/whois.md) and DNS context |
| **File Hashes** | MD5, SHA1, SHA256 hashes of known malware |
| **URL Indicators** | Malicious URLs with categorization |
| **CVE References** | Vulnerability identifiers associated with threat campaigns |

## API Access

OTX provides a comprehensive [REST API](@/glossary/rest-api.md) at `https://otx.alienvault.com/api/v1/` with free access after registration. The API supports searching pulses, querying individual indicators, subscribing to feeds, and submitting new intelligence. Rate limits are generous at 10,000 requests per hour. The DirectConnect SDK provides client libraries for Python, Go, and Java. STIX/TAXII feeds are also available for standardized threat intelligence sharing.

## Use Cases

- Enriching suspicious indicators discovered during [incident response](@/glossary/incident-response.md)
- Automated threat feed integration for [SIEM](@/glossary/siem.md) and firewall rule generation
- Researching specific threat actors and their known infrastructure
- Validating whether observed network activity matches known campaigns
- Contributing organizational threat observations to the community

## Integration

Prismatic Platform integrates AlienVault OTX as a primary community threat intelligence source. IOC lookups are performed automatically when new indicators are discovered by other platform modules. OTX pulse data is correlated with VirusTotal, AbuseIPDB, and [GreyNoise](@/glossary/greynoise.md) intelligence to produce multi-source threat assessments. The adapter maintains pulse subscriptions for continuous threat feed updates.

## Related Sources

- [VirusTotal](/osint/virustotal/) - Multi-engine malware and URL analysis
- [AbuseIPDB](/osint/abuseipdb/) - IP abuse reporting and reputation
- [GreyNoise](/osint/greynoise/) - Internet scanner identification
- [Pulsedive](/osint/pulsedive/) - Additional threat intelligence platform
- [ThreatFox](/osint/threatfox/) - IOC sharing by abuse.ch
