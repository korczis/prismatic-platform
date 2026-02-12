+++
title = "Agent Registry"
weight = 17
[extra]
category = "agents"
description = "Central catalog of all 404+ AIAD agents with capabilities and authority levels"
related_terms = ["aiad", "agent-tier", "archer-supreme", "supreme-commander", "blackboard", "color-teams", "agent"]
+++

## Definition

The Agent Registry is the centralized catalog that indexes all AIAD-compliant agents in the Prismatic Platform. It records each agent's call sign, authority tier, domain specialization, capabilities, and operational status. The registry is maintained in `.claude/AGENT_REGISTRY.md` and auto-indexed by the AIAD toolchain via `./.aiad/bin/aiad index`. It serves as the single source of truth for agent discovery, preventing duplicate definitions and ensuring governance across the entire agent ecosystem.

## Context in Prismatic

With 404 agents (434 including runtime-generated agents) across 14 domains, the Agent Registry provides discoverability and governance at scale. Agents are indexed by scanning all `.agent.md` files under `.aiad/agents/`. The registry enables Supreme Commander to locate and coordinate specialists, supports agent composition for complex workflows, and ensures no duplicate or conflicting agent definitions exist. Color Teams (20 security agents across 6 teams) are registered alongside domain specialists, evolution agents, and quality enforcement agents.

## Key Characteristics

- **Auto-Indexing**: The `aiad index` command automatically discovers and catalogs all `.agent.md` files in the AIAD directory
- **Authority Tracking**: Each agent entry includes its L1-L5 tier classification, determining operational scope and override capabilities
- **Domain Classification**: Agents are categorized across 14 domains including security, quality, evolution, storage, and intelligence
- **Runtime Extension**: 30 additional runtime-generated agents supplement the 404 statically defined agents

## Related Terms

- [AIAD](@/glossary/aiad.md) - The agent definition standard governing all registered agents
- [Agent Tier](@/glossary/agent-tier.md) - L1-L5 authority classification indexed in the registry
- [Supreme Commander](@/glossary/supreme-commander.md) - L5 agent using the registry for cross-domain coordination
- [Color Teams](@/glossary/color-teams.md) - 20 security agents registered across 6 teams
- [Blackboard](@/glossary/blackboard.md) - Shared knowledge store enabling registered agent coordination

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Agents](@/agents/_index.md) - Full agent catalog
