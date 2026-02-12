+++
title = "Strategic Command"
weight = 15
[extra]
description = "L4 Multi-domain coordination agent tier for cross-cutting operations"
category = "agents"
related_terms = ["agent-tier", "tactical-execution", "supreme-commander", "aiad", "archer-supreme"]
+++

## Definition

Strategic Command is the L4 agent tier responsible for multi-domain coordination and cross-cutting operational management. L4 agents bridge multiple L2-L3 specialist teams, manage complex workflows that span application boundaries, and escalate to L5 Supreme agents when operations exceed their authority scope. They serve as the coordination layer between focused specialists and supreme authority.

## Context in Prismatic

Within the Prismatic Platform, L4 Strategic Command agents handle operations like coordinating a security audit that involves Red Team findings, Blue Team defenses, and Quality Gate enforcement simultaneously. Color Team commanders (`red-commander`, `blue-commander`, `purple-coordinator`) operate at L3 within their domains but coordinate through L4 patterns when cross-team synthesis is required.

## Key Characteristics

- **Multi-Domain Coordination**: Bridges multiple specialist teams for cross-cutting operational workflows
- **Escalation Gateway**: Routes operations exceeding L4 authority to L5 Supreme agents for resolution
- **Cross-Team Synthesis**: Coordinates between Color Teams, quality systems, and domain specialists
- **Bounded Authority**: Clear scope limits with defined escalation paths to Supreme authority

## Related Terms

- [Agent Tier](@/glossary/agent-tier.md) - Full L1-L5 classification system
- [Tactical Execution](@/glossary/tactical-execution.md) - L2 focused domain specialists coordinated by L4
- [Supreme Commander](@/glossary/supreme-commander.md) - L5 strategic coordination receiving L4 escalations
- [AIAD](@/glossary/aiad.md) - Agent definition standard for all tier classifications
- [Purple Team](@/glossary/purple-team.md) - Cross-team synthesis example at L3 coordination level

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Agents](@/agents/_index.md) - Full agent catalog
