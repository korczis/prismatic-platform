+++
title = "OSINT Intelligence Agents"
weight = 2
[extra]
icon = "search"
color = "blue"
agent_count = 62
commands = ["/investigate", "/email-osint", "/google-hacking", "/person-investigate"]
description = "Multi-source intelligence gathering across 27 EU countries"
+++

## Overview

OSINT (Open Source Intelligence) agents form the reconnaissance backbone of Prismatic. These specialists gather, correlate, and analyze publicly available information from hundreds of sources across 27 EU member states.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **ghost-recon** | L3 | Stealth OSINT | Low-profile reconnaissance |
| **delta-force** | L3 | Precision OSINT | Targeted entity investigation |
| **navy-seal** | L3 | Deep-water OSINT | Breach correlation, dark web |
| **green-beret** | L3 | Unconventional OSINT | Non-standard sources |
| **falcon-strike** | L3 | Rapid Multi-vector | Fast parallel investigation |
| **siege-master** | L3 | Long-term Intel | Extended surveillance campaigns |

## Key Capabilities

### Multi-Source Intelligence

| Source Category | Examples | Coverage |
|-----------------|----------|----------|
| **Government Registries** | ARES, Justice.cz, Katastr | 27 EU countries |
| **Corporate Data** | Company registrations, ownership | Full beneficial owner chains |
| **Financial** | Insolvency, liens, judgments | [Real-time monitoring](@/capabilities/real-time-monitoring.md) |
| **Social Media** | LinkedIn, Facebook, Twitter | Profile correlation |
| **Technical** | DNS, [WHOIS](@/glossary/whois.md), certificates | Infrastructure mapping |
| **Breach Data** | HIBP, leaked databases | Credential exposure |

### Email OSINT Pipeline

```
Email Input → Domain Extraction → MX Analysis → HIBP Check
    ↓              ↓                  ↓            ↓
Social Lookup  DNS Records    Mail Provider   Breaches
    ↓              ↓                  ↓            ↓
        └──────────┴──────────────────┴────────────┘
                           ↓
                   Correlation Engine
                           ↓
                   Intelligence Report
```

### Google Hacking

Advanced search operators for discovering:
- Exposed documents (filetype:pdf, filetype:xlsx)
- Login portals (inurl:admin, inurl:login)
- Database dumps (ext:sql, ext:db)
- Configuration files (ext:conf, ext:env)
- API keys and credentials

## Integration Points

- **Czech [Registry](@/glossary/registry-otp.md)**: Full ARES, Justice.cz, Land Registry integration
- **EU Sources**: Cross-border company registry access
- **Breach Correlation**: Automatic HIBP and custom breach database checking
- **Report Generation**: Automated intelligence report creation

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/investigate` | Comprehensive multi-source investigation | L2+ |
| `/email-osint` | Email-based intelligence gathering | L2+ |
| `/google-hacking` | Advanced Google search operators | L2+ |
| `/person-investigate` | Individual person investigation | L2+ |
| `/ghost-recon` | Stealth reconnaissance mode | L3 |
| `/delta-force` | Precision targeted investigation | L3 |
