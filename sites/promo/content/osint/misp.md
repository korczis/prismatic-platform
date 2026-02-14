+++
title = "MISP"
weight = 66
[extra]
category = "global"
type = "threat"
module = "Misp"
description = "Malware Information Sharing Platform - structured threat intelligence sharing"
has_api = true
url = "https://misp-project.org"
rate_limit = "Instance-dependent"
capabilities = ["IOC Sharing", "Event Correlation", "Taxonomy Tagging", "Galaxy Clustering", "Feed Integration", "STIX Export"]
+++

## Overview

MISP (Malware Information Sharing Platform) is the open-source standard for structured [threat intelligence](@/glossary/threat-intelligence.md) sharing. It enables organizations to share, store, and correlate Indicators of Compromise (IOCs) of targeted attacks, threat intelligence, financial fraud information, vulnerability information, and counter-terrorism data. MISP communities share millions of IOCs through interconnected instances.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **IOC Events** | Structured threat intelligence events |
| **Attributes** | IP, domain, hash, email, URL indicators |
| **Objects** | Structured data (file, network, person) |
| **Galaxies** | Threat actor, tool, and technique clusters |
| **Taxonomies** | Classification tags (TLP, admiralty, PAP) |
| **Feeds** | Automated IOC feed integration |

## Use Cases

### Threat Intelligence Sharing
- Share IOCs with trusted partners and communities
- Consume intelligence from CERT feeds
- Correlate indicators across multiple organizations
- Build community-sourced threat databases

### Incident Response
- Rapidly check indicators against community knowledge
- Classify incidents using standardized taxonomies
- Share findings with ISACs and CERTs
- Track threat campaigns across events

### Threat Hunting
- Search for related indicators using correlation
- Use galaxy clusters to identify threat actor patterns
- Build detection rules from shared intelligence
- Monitor for indicators across your infrastructure

## Integration

```elixir
# Search MISP for IOC
{:ok, events} = Misp.search(attribute_value: "1.2.3.4", type: :ip_src)

# Get event details
{:ok, event} = Misp.event(event_id)

# Create event with attributes
{:ok, created} = Misp.create_event(%{
  info: "Phishing campaign targeting finance sector",
  attributes: [
    %{type: "domain", value: "phish.example.com"},
    %{type: "ip-dst", value: "1.2.3.4"}
  ],
  tags: ["tlp:amber", "misp-galaxy:threat-actor=\"APT28\""]
})
```

## Related Sources

- [AlienVault OTX](/osint/alienvault-otx/) - Open threat exchange
- [ThreatFox](/osint/threatfox/) - IOC sharing by abuse.ch
- [VirusTotal](/osint/virustotal/) - Multi-engine threat analysis
- [CIRCL](/osint/circl-lu/) - Luxembourg CERT (MISP developer)
- [MITRE ATT&CK](/osint/mitre-attack/) - TTP framework
