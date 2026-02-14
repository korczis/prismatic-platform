+++
title = "/presales"
weight = 1860
[extra]
category = "Presales"
description = "Presales intelligence for company analysis and opportunity identification"
syntax = "/presales [options]"
authority = "L2+"
agent = "presales-intelligence-commander"
status = "Production"
usage = "low"
+++

## Overview

**/presales** is a production command in the **Presales** category of the Prismatic Platform. Presales intelligence for company analysis and opportunity identification

This command operates under the **L2+** authority level and is executed by the `presales-intelligence-commander` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/presales [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `presales-intelligence-commander` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Presales |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `presales-intelligence-commander` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/presales-analyze](@/commands/presales-analyze.md) - Text, file and URL analysis for presales opportunity assessment
- [/presales-assess](@/commands/presales-assess.md) - Technical assessment of opportunities and cases
- [/presales-case](@/commands/presales-case.md) - Presales case management for status tracking and updates
- [/investigate](@/commands/investigate.md) - Launch comprehensive [OSINT](@/glossary/osint.md) investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
