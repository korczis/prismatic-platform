+++
title = "ThreatFox"
weight = 38
[extra]
icon = "shield"
color = "cyan"
category = "global"
type = "threat"
module = "ThreatFox"
source_type = "threat"
description = "IOC sharing platform by abuse.ch - crowd-sourced indicators of compromise for malware tracking"
has_api = true
url = "https://threatfox.abuse.ch"
rate_limit = "Free, rate limits apply per endpoint"
capabilities = ["IOC Submission", "IOC Search", "Malware Family Lookup", "Tag-Based Search", "Bulk Export", "STIX/TAXII Feed"]
+++

## Overview

ThreatFox is an open [threat intelligence](@/glossary/threat-intelligence.md) platform operated by abuse.ch, a well-respected Swiss non-profit focused on fighting malware and botnets. ThreatFox enables security researchers to share indicators of compromise (IOCs) associated with malware, including command-and-control (C2) server addresses, botnet infrastructure, payload delivery URLs, and file hashes. Each IOC is tagged with the associated malware family, threat type, and confidence level.

For [OSINT](@/glossary/osint.md) and threat intelligence analysts, ThreatFox provides a high-quality, community-curated source of malware IOCs that is particularly strong for tracking botnet infrastructure, ransomware C2 servers, and commodity malware campaigns. Its association with abuse.ch's other projects (URLhaus, Malware Bazaar, Feodo Tracker) provides a comprehensive malware intelligence ecosystem.

## Key Features

- Community-curated IOCs tagged with malware families and MITRE ATT&CK TTPs
- Association with abuse.ch ecosystem (URLhaus, Malware Bazaar, Feodo Tracker)
- STIX/TAXII compliant feeds for automated integration
- Bulk data exports in CSV and JSON for offline analysis

## Data Points

| Data Type | Description |
|-----------|-------------|
| **IP:Port** | C2 server addresses with port numbers |
| **Domain** | Malicious domains used in campaigns |
| **URL** | Payload delivery and phishing URLs |
| **File Hash** | MD5, SHA256 hashes of malware samples |
| **Malware Family** | Identified malware family (Emotet, Qakbot, etc.) |
| **MITRE ATT&CK** | Associated tactics, techniques, and procedures |

## API Access

ThreatFox provides a free [REST API](@/glossary/rest-api.md) at `https://threatfox-api.abuse.ch/api/v1/` with JSON responses. No authentication is required for most endpoints. The API supports IOC queries by indicator value, malware family, tag, or date range. Bulk exports are available for downloading the complete IOC database. STIX/TAXII feeds are available for standardized threat intelligence sharing integration. Daily data dumps are published for offline processing.

## Use Cases

- Blocking known malware C2 infrastructure in firewalls and proxies
- Enriching security alerts with malware family attribution
- Tracking the evolution of botnet and ransomware infrastructure
- Validating whether observed network connections match known threats
- Building detection rules based on community-shared IOCs

## Integration

Prismatic Platform integrates ThreatFox as a specialized malware intelligence source within the threat intelligence pipeline. IOCs are cross-referenced with AlienVault OTX, VirusTotal, and Pulsedive for multi-source validation. ThreatFox's malware family tagging provides critical context for automated incident classification. The adapter subscribes to daily feeds and maintains a local mirror for low-latency lookups.

## Related Sources

- [VirusTotal](/osint/virustotal/) - Multi-engine malware analysis for hash validation
- [AlienVault OTX](/osint/alienvault-otx/) - Community threat intelligence
- [Pulsedive](/osint/pulsedive/) - Threat intelligence enrichment
- [AbuseIPDB](/osint/abuseipdb/) - IP abuse reporting
- [URLscan](/osint/urlscan/) - URL and website analysis
