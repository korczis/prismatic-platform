+++
title = "AIAD"
weight = 11
[extra]
description = "AI-Agent Interface Definition standard governing 404+ platform agents"
category = "agents"
abbreviation = "AIAD"
related_terms = ["agent-tier", "agent-registry", "nm-nd", "archer-supreme", "ollama", "3nl", "agent", "openapi", "pvm", "rbac", "strategic-command", "supreme-commander", "tactical-execution", "three-nl"]
+++

## Definition

AIAD (AI-Agent Interface Definition) is the standardized specification format for defining AI agents within the Prismatic Platform. Each AIAD definition declares an agent's authority level (L1-L5), capabilities, input/output contracts, enforcement blocks (including mandatory NM/ND doctrine compliance), and operational constraints. The standard covers agents, commands, pipelines, policies, and adapters, providing a unified governance layer across all autonomous components.

## Context in Prismatic

The Prismatic Platform operates 404+ AIAD-compliant agents across 14 domains, from tactical execution specialists to supreme authority commanders. Every agent is defined in a `.agent.md` file under `.aiad/agents/`, indexed by the AIAD toolchain (`./aiad/bin/aiad index`), and registered in the central Agent Registry. The AIAD standard ensures uniform governance, discoverability, and interoperability across all agents, with each definition carrying a mandatory NM/ND enforcement block.

## Key Characteristics

- **Standardized Contracts**: Every agent declares input/output types, authority scope, and operational constraints in a machine-readable format
- **Authority Classification**: Agents are tiered from L1 (basic) through L5 (supreme), with each level granting progressively broader platform access
- **Mandatory Enforcement**: All AIAD definitions must include `enforcement: doctrine: "no-mercy-no-doubts"` compliance blocks
- **Full Ecosystem Coverage**: The standard extends beyond agents to commands, pipelines, policies, and adapters for complete platform governance

## Related Terms

- [Agent Registry](@/glossary/agent-registry.md) - Central catalog of all AIAD agents
- [Agent Tier](@/glossary/agent-tier.md) - L1-L5 authority classification system
- [NM/ND Doctrine](@/glossary/nm-nd.md) - Mandatory enforcement block in all AIAD definitions
- [Archer Supreme](@/glossary/archer-supreme.md) - Example L5 AIAD agent for crisis resolution
- [Supreme Commander](@/glossary/supreme-commander.md) - L5 strategic coordination agent
- [3NL Framework](@/glossary/three-nl.md) - Epistemic integration framework connected through AIAD

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
