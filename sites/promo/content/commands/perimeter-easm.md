+++
title = "/perimeter-easm"
weight = 1450
[extra]
category = "Perimeter"
description = "Advanced EASM dashboard with security ratings (A-F)"
syntax = "/perimeter-easm [options]"
authority = "L3"
agent = "perimeter-scanner"
status = "Production"
usage = "medium"
+++

## Overview

**/perimeter-easm** is a production command in the **Perimeter** category of the Prismatic Platform. Advanced EASM dashboard with security ratings (A-F)

This command operates under the **L3** authority level and is executed by the `perimeter-scanner` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/perimeter-easm [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `perimeter-scanner` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Perimeter |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `perimeter-scanner` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/perimeter](@/commands/perimeter.md) - External attack surface management dashboard and overview
- [/perimeter-assets](@/commands/perimeter-assets.md) - Asset inventory with domain, IP, certificate discovery
- [/perimeter-compliance](@/commands/perimeter-compliance.md) - NIS2 and ZKB compliance assessment with gap analysis
- [/investigate](@/commands/investigate.md) - Launch comprehensive OSINT investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
