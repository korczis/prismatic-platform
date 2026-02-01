+++
title = "/cer-report"
weight = 1610
[extra]
category = "Compliance"
description = "Czech company compliance report generation from ICO identifier"
syntax = "/cer-report [options]"
authority = "L2+"
agent = "cer-compliance-commander"
status = "Production"
usage = "medium"
+++

## Overview

**/cer-report** is a production command in the **Compliance** category of the Prismatic Platform. Czech company compliance report generation from ICO identifier

This command operates under the **L2+** authority level and is executed by the `cer-compliance-commander` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/cer-report [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `cer-compliance-commander` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Compliance |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `cer-compliance-commander` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/cer-screen](@/commands/cer-screen.md) - Employee screening for compliance and background verification
- [/cer-vet](@/commands/cer-vet.md) - Czech company vetting using 8-digit ICO identifier
- [/investigate](@/commands/investigate.md) - Launch comprehensive OSINT investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
