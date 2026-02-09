+++
title = "Blackboard"
weight = 73
[extra]
description = "Shared knowledge store enabling multi-agent coordination and reasoning"
category = "architecture"
related_terms = ["kuzudb", "ets", "garden", "agent-registry", "mycelial-network"]
+++

## Definition

The Blackboard is a shared knowledge store pattern that enables multiple agents to coordinate through a common data structure. Agents read from and write to the Blackboard asynchronously, with each agent contributing partial solutions to problems that require multi-agent reasoning. The pattern decouples agents from each other while enabling collaborative problem-solving.

## Context

Within the Prismatic Platform, the Blackboard pattern originates from the GARDEN legacy knowledge base and has been modernized for the current agent architecture. With 404+ agents operating across 14 domains, the Blackboard provides a coordination mechanism that scales beyond direct agent-to-agent communication. Color Teams use Blackboard patterns for sharing findings across the Gray-Red-Blue-Purple signal flow. The Blackboard is backed by ETS for high-speed access and KuzuDB for relationship-rich knowledge graphs.

## See Also

- [GARDEN](/glossary/garden/) - Source of the Blackboard pattern
- [KuzuDB](/glossary/kuzudb/) - Graph storage backing the Blackboard
- [ETS](/glossary/ets/) - In-memory storage for fast Blackboard access
- [Agent Registry](/glossary/agent-registry/) - Agents interacting via Blackboard
