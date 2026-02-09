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

AIAD (AI-Agent Interface Definition) is the standardized specification format for defining AI agents within the Prismatic Platform. Each AIAD definition declares an agent's authority level (L1-L5), capabilities, input/output contracts, enforcement blocks (including mandatory NM/ND doctrine compliance), and operational constraints. The standard covers agents, commands, pipelines, policies, and adapters.

## Context

The Prismatic Platform operates 404+ AIAD-compliant agents across 14 domains, from tactical execution specialists to supreme authority commanders. Every agent is defined in a `.agent.md` file under `.aiad/agents/`, indexed by the AIAD toolchain (`./aiad/bin/aiad index`), and registered in the central Agent Registry. The AIAD standard ensures uniform governance, discoverability, and interoperability across all agents.

## See Also

- [Agent Registry](/glossary/agent-registry/) - Central catalog of all AIAD agents
- [Agent Tier](/glossary/agent-tier/) - L1-L5 authority classification
- [NM/ND Doctrine](/glossary/nm-nd/) - Mandatory enforcement block in all AIAD definitions
- [Archer Supreme](/glossary/archer-supreme/) - Example L5 AIAD agent
