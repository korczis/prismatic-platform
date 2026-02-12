+++
title = "Prismatic Agents"
weight = 46
[extra]
category = "agents"
description = "Agent runtime engine managing 434 AIAD agents across 14 domains"
related_terms = ["aiad", "agent", "agent-registry", "agent-tier", "supervision-tree", "genserver"]
+++

## Definition

Prismatic Agents (`prismatic_agents`) is the runtime engine that manages the lifecycle, coordination, and execution of the platform's 434 AIAD agents across 14 operational domains. The application provides agent registration, discovery, dispatch, and monitoring through OTP-supervised processes. Each agent has a defined tier level (L1-L5), operational domain, and capability set specified in AIAD agent definition files. The runtime handles agent activation, message routing, telemetry emission, and graceful degradation when agents fail.

## Context in Prismatic

Within the Prismatic Platform's 89-app umbrella, prismatic_agents serves as the central agent coordination hub. The 434 runtime agents span domains including security (Color-Team agents), intelligence (OSINT agents), quality (guardian agents), evolution (autoevolve agents), and tactical (ARCHER, Supreme Commander). The Agent Registry caches agent definitions in ETS for O(1) lookup. Agent coordination uses supervised GenServer processes with the platform's message-passing architecture. The AIAD standard governs agent specification format, ensuring all agents follow consistent patterns for discovery and dispatch.

## Key Characteristics

- **434 Runtime Agents**: Full agent complement across 14 operational domains with tiered authority levels
- **OTP Supervised**: Every agent runs under supervision with automatic restart and graceful degradation
- **ETS-Cached Registry**: Agent definitions cached in ETS tables for O(1) lookup during dispatch
- **AIAD Compliant**: All agents follow the AIAD specification standard for consistent lifecycle management

## Related Terms

- [AIAD](@/glossary/aiad.md) - Agent integration standard governing agent specification and lifecycle
- [Agent](@/glossary/agent.md) - Individual AI agent unit managed by the runtime engine
- [Agent Registry](@/glossary/agent-registry.md) - Registration system for agent discovery and lookup
- [Agent Tier](@/glossary/agent-tier.md) - Authority level classification for runtime agents
- [Supervision Tree](@/glossary/supervision-tree.md) - OTP hierarchy managing agent process lifecycles

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
