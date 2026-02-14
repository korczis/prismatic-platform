+++
title = "Pulsedive"
weight = 37
[extra]
icon = "shield"
color = "cyan"
category = "global"
type = "threat"
module = "Pulsedive"
source_type = "threat"
description = "Threat intelligence platform - IOC enrichment, risk scoring, and threat feed aggregation"
has_api = true
url = "https://pulsedive.com"
rate_limit = "Free: 30 req/min, Pro: 100 req/min, Enterprise: custom"
capabilities = ["IOC Enrichment", "Risk Scoring", "Threat Feeds", "Passive DNS", "WHOIS History", "Linked Indicators"]
+++

## Overview

Pulsedive is a community-driven [threat intelligence](@/glossary/threat-intelligence.md) platform that aggregates indicators of compromise from dozens of open-source threat feeds and enriches them with contextual data including passive DNS, [WHOIS](@/glossary/whois.md), port scans, and web content analysis. Unlike raw feed aggregators, Pulsedive assigns [risk score](@/glossary/risk-score.md)s to indicators based on multiple data points and maintains bidirectional links between related indicators, enabling analysts to pivot from one IOC to discover connected infrastructure.

For [OSINT](@/glossary/osint.md) analysts, Pulsedive provides a unified view of threat intelligence that combines data from numerous feeds with automated enrichment. Its linking capability is particularly valuable for mapping the infrastructure of threat actors across IPs, domains, and URLs.

## Key Features

- Multi-source indicator enrichment with automated risk scoring
- Bidirectional indicator linking (IP to domain, domain to URL, etc.)
- Integration with 40+ open-source threat feeds
- On-demand scanning and passive reconnaissance of indicators

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Risk Score** | Calculated risk level (none, low, medium, high, critical) |
| **Passive DNS** | Historical DNS resolutions for domains and IPs |
| **WHOIS Data** | Registration information with history |
| **Port Scan** | Open ports and services detected on IPs |
| **Feed Matches** | Which threat feeds include this indicator |
| **Linked IOCs** | Related indicators discovered through enrichment |

## API Access

Pulsedive provides a [REST API](@/glossary/rest-api.md) at `https://pulsedive.com/api/` with JSON responses. The free tier supports 30 requests per minute with access to indicator lookups, threat searches, and feed data. Pro plans ($30/month) increase limits to 100 requests per minute and add bulk queries and advanced search. Enterprise plans offer custom limits and on-premise deployment. Authentication uses API key.

## Use Cases

- Enriching indicators discovered during [incident response](@/glossary/incident-response.md) with risk context
- Pivoting from a single IOC to discover related threat infrastructure
- Aggregating multiple threat feeds into a unified intelligence view
- Automated triage of security alerts using Pulsedive risk scores
- Building threat actor profiles through linked indicator analysis

## Integration

Prismatic Platform integrates Pulsedive as a complementary threat intelligence source alongside AlienVault OTX, VirusTotal, and AbuseIPDB. Pulsedive's risk scoring provides a normalized threat assessment that helps prioritize investigation efforts. Its indicator linking capability is used to automatically expand investigations from single IOCs to related infrastructure networks.

## Related Sources

- [AlienVault OTX](/osint/alienvault-otx/) - Community threat intelligence with pulses
- [VirusTotal](/osint/virustotal/) - Multi-engine malware analysis
- [ThreatFox](/osint/threatfox/) - IOC sharing by abuse.ch
- [AbuseIPDB](/osint/abuseipdb/) - IP abuse reporting and reputation
- [GreyNoise](/osint/greynoise/) - Scanner and noise identification
