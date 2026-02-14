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

**/perimeter-[easm](@/glossary/easm.md)** is a production command in the **Perimeter** category of the Prismatic Platform. Advanced EASM dashboard with [security rating](@/glossary/security-rating.md)s (A-F)

This command operates under the **L3** authority level and is executed by the `perimeter-scanner` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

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
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `perimeter-scanner` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/perimeter](@/commands/perimeter.md) - External [attack surface](@/glossary/attack-surface.md) management dashboard and overview
- [/perimeter-assets](@/commands/perimeter-assets.md) - Asset inventory with domain, IP, certificate discovery
- [/perimeter-compliance](@/commands/perimeter-compliance.md) - [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md) compliance assessment with gap analysis
- [/investigate](@/commands/investigate.md) - Launch comprehensive [OSINT](@/glossary/osint.md) investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
