+++
title = "/color-team"
weight = 1150
[extra]
category = "Color Teams"
description = "Color team status overview across all 6 teams"
syntax = "/color-team [options]"
authority = "L3+"
agent = "supreme-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/color-team** is a production command in the **[Color Teams](@/glossary/color-teams.md)** category of the Prismatic Platform. Color team status overview across all 6 teams

This command operates under the **L3+** authority level and is executed by the `supreme-coordinator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/color-team [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3+ |
| **Executing Agent** | `supreme-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Color Teams |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `supreme-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/red-team](@/commands/red-team.md) - [Red team](@/glossary/red-team.md) adversarial simulation scenario execution
- [/blue-team](@/commands/blue-team.md) - [Blue team](@/glossary/blue-team.md) epistemic defense posture assessment
- [/purple-team](@/commands/purple-team.md) - [Purple team](@/glossary/purple-team.md) Red-Blue synthesis and closure analysis
- [/manipulation-detect](@/commands/manipulation-detect.md) - Detect manipulation attempts using epistemic analysis
- [/manipulation-protect](@/commands/manipulation-protect.md) - Activate manipulation protection defenses
- [/manipulation-techniques](@/commands/manipulation-techniques.md) - View manipulation technique taxonomy and counter-measures
