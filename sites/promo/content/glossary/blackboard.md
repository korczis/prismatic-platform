+++
title = "Blackboard"
weight = 73
[extra]
category = "architecture"
description = "Shared knowledge store enabling multi-agent coordination and reasoning"
related_terms = ["kuzudb", "ets", "garden", "agent-registry", "mycelial-network", "intelligence-fusion"]
+++

## Definition

The Blackboard is a shared knowledge store pattern that enables multiple agents to coordinate through a common data structure. Agents read from and write to the Blackboard asynchronously, with each agent contributing partial solutions to problems that require multi-agent reasoning. The pattern decouples agents from each other while enabling collaborative problem-solving. Unlike direct message-passing, the Blackboard provides persistent shared state that agents can inspect and augment independently, making it ideal for complex analytical tasks requiring diverse expertise.

## Context in Prismatic

Within the Prismatic Platform, the Blackboard pattern originates from the GARDEN legacy knowledge base (22 repositories, 3,050+ files, 20+ years of accumulated knowledge) and has been modernized for the current 434-agent architecture. With agents operating across 14 domains, the Blackboard provides a coordination mechanism that scales beyond direct agent-to-agent communication. Color Teams use Blackboard patterns for sharing findings across the Gray-Red-Blue-Purple signal flow. The Blackboard is backed by ETS for high-speed access and KuzuDB for relationship-rich knowledge graphs.

## Key Characteristics

- **Asynchronous Coordination**: Agents contribute partial solutions independently without blocking, enabling parallel problem-solving
- **Persistent Shared State**: Knowledge persists across agent interactions, allowing late-joining agents to access accumulated findings
- **Multi-Backend Storage**: ETS provides microsecond-latency access while KuzuDB enables relationship traversal for complex queries
- **GARDEN Heritage**: Pattern draws on 20+ years of knowledge management patterns from the GARDEN legacy repository ecosystem

## Related Terms

- [GARDEN](@/glossary/garden.md) - Source of the Blackboard pattern with 22 repos of legacy knowledge
- [KuzuDB](@/glossary/kuzudb.md) - Graph storage backing relationship-rich Blackboard queries
- [ETS](@/glossary/ets.md) - In-memory storage for high-speed Blackboard access
- [Agent Registry](@/glossary/agent-registry.md) - Registry of 434 agents interacting via Blackboard
- [Intelligence Fusion](@/glossary/intelligence-fusion.md) - Multi-source correlation leveraging Blackboard data
- [Mycelial Network](@/glossary/mycelial-network.md) - Knowledge propagation network complementing Blackboard

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
