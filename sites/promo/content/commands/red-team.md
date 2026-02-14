+++
title = "/red-team"
weight = 1160
[extra]
category = "Color Teams"
description = "Red team adversarial simulation scenario execution"
syntax = "/red-team [options]"
authority = "L3"
agent = "red-commander"
status = "Production"
usage = "medium"
+++

## Overview

**/red-team** is a production command in the **[Color Teams](@/glossary/color-teams.md)** category of the Prismatic Platform. Red team adversarial simulation scenario execution

This command operates under the **L3** authority level and is executed by the `red-commander` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/red-team [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `red-commander` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Color Teams |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `red-commander` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/color-team](@/commands/color-team.md) - Color team status overview across all 6 teams
- [/blue-team](@/commands/blue-team.md) - [Blue team](@/glossary/blue-team.md) epistemic defense posture assessment
- [/purple-team](@/commands/purple-team.md) - [Purple team](@/glossary/purple-team.md) Red-Blue synthesis and closure analysis
- [/manipulation-detect](@/commands/manipulation-detect.md) - Detect manipulation attempts using epistemic analysis
- [/manipulation-protect](@/commands/manipulation-protect.md) - Activate manipulation protection defenses
- [/manipulation-techniques](@/commands/manipulation-techniques.md) - View manipulation technique taxonomy and counter-measures
