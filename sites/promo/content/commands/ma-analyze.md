+++
title = "/ma-analyze"
weight = 750
[extra]
category = "M&A Operations"
description = "Comprehensive M&A analysis including financial, legal and operational review"
syntax = "/ma-analyze [options]"
authority = "L3+"
agent = "ma-financial-analyst"
status = "Production"
usage = "medium"
+++

## Overview

**/ma-analyze** is a production command in the **M&A Operations** category of the Prismatic Platform. Comprehensive M&A analysis including financial, legal and operational review

This command operates under the **L3+** authority level and is executed by the `ma-financial-analyst` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/ma-analyze [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3+ |
| **Executing Agent** | `ma-financial-analyst` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | M&A Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `ma-financial-analyst` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/ma-create](@/commands/ma-create.md) - Create new M&A deal with target profiling and initial assessment
- [/ma-report](@/commands/ma-report.md) - Generate detailed M&A analysis report with visualizations
- [/ma-dashboard](@/commands/ma-dashboard.md) - M&A deal pipeline dashboard with real-time status tracking
- [/investigate](@/commands/investigate.md) - Launch comprehensive [OSINT](@/glossary/osint.md) investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
