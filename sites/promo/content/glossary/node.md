+++
title = "Node"
weight = 44
[extra]
category = "technology"
description = "A running instance of the BEAM virtual machine in a distributed system"
related_terms = ["beam", "cluster", "distributed-system", "otp", "process-isolation", "message-passing"]
+++

## Definition

A node in the Erlang/Elixir ecosystem is a named, running instance of the BEAM virtual machine that can communicate transparently with other nodes over a network. Nodes are identified by atoms in the format `name@host` and authenticate via shared cookies. Once connected, processes on different nodes can send messages, monitor each other, and participate in distributed supervision as if they were local. Node connectivity forms the foundation of BEAM's distributed computing model.

## Context in Prismatic

The Prismatic Platform's deployment architecture uses BEAM nodes for both development and production clustering. Fly.io deployments run multiple nodes with automatic clustering via DNS discovery. The PrismaticSupervisor application supports Horde-based distributed supervision across nodes in production, falling back to local ETS-based registries in development. The 434 runtime agents can theoretically distribute across nodes, with the platform's message-passing architecture ensuring transparent cross-node agent communication.

## Key Characteristics

- **Transparent Distribution**: Processes communicate across nodes using the same message-passing primitives as local communication
- **Cookie Authentication**: Nodes authenticate via shared Erlang cookies before establishing trusted connections
- **Global Process Registry**: Named processes can be registered globally across all connected nodes
- **Automatic Monitoring**: Process monitors and links work transparently across node boundaries

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine that each node runs as an instance of
- [Cluster](@/glossary/cluster.md) - Group of connected nodes forming a distributed system
- [Distributed System](@/glossary/distributed-system.md) - Architecture pattern enabled by node connectivity
- [Message Passing](@/glossary/message-passing.md) - Communication model that works transparently across nodes
- [Process Isolation](@/glossary/process-isolation.md) - Isolation model maintained across node boundaries

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
