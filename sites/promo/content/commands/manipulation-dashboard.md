+++
title = "/manipulation-dashboard"
weight = 1140
[extra]
category = "Defensive Security"
description = "Manipulation detection dashboard with threat indicators"
syntax = "/manipulation-dashboard [options]"
authority = "L2+"
agent = "manipulation-detector"
status = "Production"
usage = "low"
+++

## Overview

**/manipulation-dashboard** is a production command in the **Defensive Security** category of the Prismatic Platform. Manipulation detection dashboard with threat indicators

This command operates under the **L2+** authority level and is executed by the `manipulation-detector` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/manipulation-dashboard [options]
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
| Prismatic Agents | Executed by `manipulation-detector` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/manipulation-detect](@/commands/manipulation-detect.md) - Detect manipulation attempts using epistemic analysis
- [/manipulation-protect](@/commands/manipulation-protect.md) - Activate manipulation protection defenses
- [/manipulation-techniques](@/commands/manipulation-techniques.md) - View manipulation technique taxonomy and counter-measures
- [/emergency](@/commands/emergency.md) - Emergency response and crisis management activation
- [/archer-supreme](@/commands/archer-supreme.md) - Supreme authority activation for platform-wide operations
- [/dark-ops](@/commands/dark-ops.md) - NABLA structural crisis detection and dark operations analysis
