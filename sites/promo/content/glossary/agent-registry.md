+++
title = "Agent Registry"
weight = 17
[extra]
description = "Central catalog of all 404+ AIAD agents with capabilities and authority levels"
category = "agents"
related_terms = ["aiad", "agent-tier", "archer-supreme", "supreme-commander", "blackboard"]
+++

## Definition

The Agent Registry is the centralized catalog that indexes all AIAD-compliant agents in the Prismatic Platform. It records each agent's call sign, authority tier, domain specialization, capabilities, and operational status. The registry is maintained in `.claude/AGENT_REGISTRY.md` and auto-indexed by the AIAD toolchain.

## Context

With 404+ agents (434 including runtime-generated agents) across 14 domains, the Agent Registry provides discoverability and governance. Agents are indexed via `./.aiad/bin/aiad index`, which scans all `.agent.md` files under `.aiad/agents/`. The registry enables Supreme Commander to locate and coordinate specialists, supports agent composition for complex workflows, and ensures no duplicate or conflicting agent definitions exist.

## See Also

- [AIAD](/glossary/aiad/) - The agent definition standard
- [Agent Tier](/glossary/agent-tier/) - Authority classification indexed in the registry
- [Supreme Commander](/glossary/supreme-commander/) - Agent using the registry for coordination
- [Color Teams](/glossary/color-teams/) - Security agents registered in the catalog
