+++
title = "Agent Tier"
weight = 12
[extra]
category = "agents"
description = "L1-L5 authority classification system for AIAD agents"
related_terms = ["aiad", "archer-supreme", "supreme-commander", "strategic-command", "tactical-execution", "agent-registry", "color-teams"]
+++

## Definition

The Agent Tier system classifies AIAD agents into five authority levels that determine operational scope, resource access, and override capabilities. L1 (Basic) handles routine tasks with limited scope. L2 (Tactical Execution) performs focused domain operations within sandboxed boundaries. L3 (Strategic Command) coordinates across multiple domains with elevated privileges. L4 (Multi-Domain Strategic) manages complex cross-cutting concerns spanning the entire platform. L5 (Supreme) holds unlimited platform-wide authority for impossible missions and crisis resolution.

## Context in Prismatic

Within the Prismatic Platform's 434 agents, tiers create a strict authority hierarchy preventing conflicts and ensuring proportional access control. L2 agents like Red Team specialists execute within sandboxed domains and cannot override L3 decisions. L3 commanders like `blue-commander` synthesize evidence across their team. L4 agents manage cross-domain concerns like quality enforcement and evolution. L5 agents like Archer Supreme and Supreme Commander can override any lower-tier decision and access unlimited platform resources. The tier system is enforced by the AIAD standard and validated in the Agent Registry.

## Key Characteristics

- **Hierarchical Override**: Higher-tier agents can override decisions of any lower tier, with L5 having absolute authority
- **Scoped Access**: Each tier has precisely defined resource access boundaries, from single-domain (L1-L2) to platform-wide (L5)
- **Safety-Critical Designation**: Some agents carry a "safety-critical" flag regardless of tier, granting override authority for safety concerns
- **Proportional Governance**: 404+ agents are distributed across tiers to prevent authority concentration at any single level

## Related Terms

- [AIAD](@/glossary/aiad.md) - The standard defining tier specifications and enforcement rules
- [Archer Supreme](@/glossary/archer-supreme.md) - L5 Supreme authority agent for crisis resolution
- [Agent Registry](@/glossary/agent-registry.md) - Central catalog tracking agent tier assignments
- [Tactical Execution](@/glossary/tactical-execution.md) - L2 tier definition for focused operations
- [Strategic Command](@/glossary/strategic-command.md) - L3-L4 tier definition for coordination roles
- [Color Teams](@/glossary/color-teams.md) - Security teams with tiered agent hierarchies

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Agents](@/agents/_index.md) - Full agent catalog
