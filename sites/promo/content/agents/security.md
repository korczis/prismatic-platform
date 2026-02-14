+++
title = "Security Operations Agents"
weight = 3
[extra]
icon = "shield"
color = "red"
agent_count = 38
commands = ["/security-audit", "/perimeter", "/cer-vet", "/cer-screen"]
description = "External attack surface management and compliance"
+++

## Overview

Security Operations agents handle defensive security, compliance assessment, and external [attack surface](@/glossary/attack-surface.md) management. These agents integrate with the Color-Team framework for adversarial-defensive synthesis.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **perimeter-scanner** | L3 | [EASM](@/glossary/easm.md) | External attack surface discovery |
| **compliance-auditor** | L3 | Compliance | [NIS2](@/glossary/nis2.md), [ZKB](@/glossary/zkb.md), [GDPR](@/glossary/gdpr.md) assessment |
| **vulnerability-analyst** | L3 | Vuln Assessment | [CVE](@/glossary/cve.md) correlation, risk scoring |
| **cer-vetter** | L2 | Supplier Risk | CER/NIS2 supplier vetting |
| **security-rater** | L2 | Scoring | A-F security grade calculation |

## Key Capabilities

### External Attack Surface Management (EASM)

[Prismatic Perimeter](@/glossary/prismatic-perimeter.md) provides comprehensive EASM capabilities:

| Component | Function | Output |
|-----------|----------|--------|
| **Asset Discovery** | Enumerate domains, subdomains, IPs | Full asset inventory |
| **Certificate Analysis** | SSL/[TLS](@/glossary/tls.md) certificate validation | Expiry alerts, misconfigs |
| **Service Detection** | Port scanning, service fingerprinting | Service inventory |
| **Vulnerability Scanning** | CVE detection, misconfig finding | Risk-prioritized vulns |
| **[Security Rating](@/glossary/security-rating.md)** | Aggregate scoring (A-F) | Comparable industry benchmark |

### Security Rating Methodology

```
Security Score = Σ(Domain Weights × Factor Scores)

Domains:
├── Network Security (25%)    → Firewall, ports, protocols
├── Application Security (25%) → Headers, cookies, HTTPS
├── DNS Security (15%)        → DNSSEC, SPF, DMARC, DKIM
├── Email Security (15%)      → Mail server config, encryption
├── Reputation (10%)          → Blacklists, malware history
└── Patching Cadence (10%)    → Update frequency, CVE response

Grade Mapping:
  A: 850-900 (Excellent)
  B: 700-849 (Good)
  C: 550-699 (Fair)
  D: 400-549 (Poor)
  F: 300-399 (Critical)
```

### Compliance Frameworks

| Framework | Jurisdiction | Requirements |
|-----------|--------------|--------------|
| **NIS2** | EU | Critical infrastructure security |
| **ZKB 264/2025** | Czech Republic | Cybersecurity obligations |
| **GDPR** | EU | Data protection & privacy |
| **[ISO 27001](@/glossary/iso-27001.md)** | International | ISMS certification |

## Integration Points

- **[Color Teams](@/glossary/color-teams.md)**: [Blue Team](@/glossary/blue-team.md) defensive posture feeds
- **Perimeter Dashboard**: [LiveView](@/glossary/liveview.md) [real-time monitoring](@/capabilities/real-time-monitoring.md)
- **Alert System**: Automated notification on rating changes
- **Report Generation**: Compliance documentation

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/perimeter` | EASM dashboard access | L2+ |
| `/security-audit` | Multi-agent security assessment | L3 |
| `/cer-vet` | CER supplier vetting | L2+ |
| `/cer-screen` | Employee/contractor screening | L2+ |
| `/compliance-check` | Framework compliance assessment | L2+ |
