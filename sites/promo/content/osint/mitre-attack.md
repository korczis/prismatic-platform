+++
title = "MITRE ATT&CK"
weight = 43
[extra]
category = "global"
type = "threat"
module = "MitreAttack"
description = "Knowledge base of adversary tactics, techniques, and procedures (TTPs)"
has_api = true
url = "https://attack.mitre.org"
rate_limit = "No rate limit, open framework"
capabilities = ["TTP Mapping", "Adversary Profiling", "Detection Engineering", "Threat Modeling", "Coverage Assessment", "Campaign Tracking"]
+++

## Overview

MITRE ATT&CK (Adversarial Tactics, Techniques, and Common Knowledge) is the global standard framework for understanding adversary behavior. It documents real-world observations of threat actor TTPs organized into a matrix covering the full attack lifecycle from initial access through impact. Every serious security operation uses ATT&CK as the common language for [threat intelligence](@/glossary/threat-intelligence.md).

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Tactics** | 14 high-level adversary goals (Reconnaissance through Impact) |
| **Techniques** | 200+ specific methods adversaries use |
| **Sub-Techniques** | 400+ granular variations of techniques |
| **Groups** | 140+ tracked threat actors with attributed TTPs |
| **Software** | 600+ malware and tools mapped to techniques |
| **Mitigations** | Defensive recommendations per technique |
| **Data Sources** | Detection data requirements per technique |

## Use Cases

### Threat Intelligence
- Map adversary campaigns to known TTPs
- Compare threat group capabilities and evolution
- Identify technique trends across the threat landscape
- Correlate IOCs with behavioral patterns

### Detection Engineering
- Assess detection coverage against the ATT&CK matrix
- Prioritize detection rule development
- Map [SIEM](@/glossary/siem.md) rules to techniques for gap analysis
- Build detection-as-code aligned to ATT&CK IDs

### Security Assessment
- [Red team](@/glossary/red-team.md) operation planning and reporting
- [Purple team](@/glossary/purple-team.md) exercise structure
- Security posture assessment against real threats
- Risk-based prioritization of defensive investments

## ATT&CK Matrix Structure

```
Reconnaissance → Resource Dev → Initial Access → Execution → Persistence
     ↓                ↓              ↓              ↓            ↓
  Active          Acquire         Phishing      Command      Registry
  Scanning        Infra           Exploit        Shell        Run Keys
  Passive         Develop          Supply        Script       Scheduled
  Recon           Accounts         Chain         API          Tasks
```

## Integration

Prismatic Platform uses ATT&CK as the canonical taxonomy for threat classification across all security modules. Perimeter findings, [OSINT](@/glossary/osint.md) intelligence, and detection events are automatically mapped to ATT&CK technique IDs.

```elixir
# Map finding to ATT&CK techniques
{:ok, mapping} = MitreAttack.classify(finding)
# => %{techniques: ["T1595.002", "T1590.001"], tactics: [:reconnaissance]}

# Get technique details
{:ok, technique} = MitreAttack.technique("T1595.002")

# Assess coverage against a threat group
{:ok, coverage} = MitreAttack.coverage_assessment("APT29", current_detections)
```

## API Access

The ATT&CK knowledge base is available as STIX 2.1 bundles via the MITRE CTI GitHub repository and the ATT&CK Workbench API. Data is freely available without authentication.

| Format | Source | Use |
|--------|--------|-----|
| STIX 2.1 | GitHub (mitre/cti) | Machine-readable threat data |
| Navigator | ATT&CK Navigator | Visual coverage mapping |
| Workbench | ATT&CK Workbench | Custom knowledge management |
| Excel | attack.mitre.org | Offline analysis |

## Related Sources

- [Exploit-DB](/osint/exploit-db/) - Exploit database mapped to CVEs and TTPs
- [NVD](/osint/nvd/) - National Vulnerability Database for [CVE](@/glossary/cve.md) context
- [VirusTotal](/osint/virustotal/) - Malware analysis with behavioral TTPs
- [ThreatFox](/osint/threatfox/) - IOC sharing with ATT&CK mapping
- [GreyNoise](/osint/greynoise/) - Scanner identification with technique context
