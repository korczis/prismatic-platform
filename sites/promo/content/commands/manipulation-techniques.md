+++
title = "/manipulation-techniques"
weight = 1130
[extra]
category = "Defensive Security"
description = "View manipulation technique taxonomy and counter-measures"
syntax = "/manipulation-techniques [options]"
authority = "L2+"
agent = "manipulation-detector"
status = "Production"
usage = "low"
+++

## Overview

**/manipulation-techniques** is a production command in the **Defensive Security** category of the Prismatic Platform. View manipulation technique taxonomy and counter-measures

This command operates under the **L2+** authority level and is executed by the `manipulation-detector` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/manipulation-techniques [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `manipulation-detector` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Defensive Security |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `manipulation-detector` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/manipulation-detect](@/commands/manipulation-detect.md) - Detect manipulation attempts using epistemic analysis
- [/manipulation-protect](@/commands/manipulation-protect.md) - Activate manipulation protection defenses
- [/manipulation-dashboard](@/commands/manipulation-dashboard.md) - Manipulation detection dashboard with threat indicators
- [/emergency](@/commands/emergency.md) - Emergency response and crisis management activation
- [/archer-supreme](@/commands/archer-supreme.md) - Supreme authority activation for platform-wide operations
- [/dark-ops](@/commands/dark-ops.md) - NABLA structural crisis detection and dark operations analysis
