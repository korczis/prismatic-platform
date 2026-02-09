+++
title = "Cluster"
weight = 12
[extra]
category = "infrastructure"
description = "Distributed Erlang cluster enabling transparent process communication and fault tolerance across multiple nodes."
related_terms = ["beam", "pubsub", "fly-io", "process-isolation", "docker"]
+++

## Definition

A Cluster in the Erlang/Elixir context is a group of connected BEAM VM nodes that can transparently communicate via message passing. Distributed Erlang provides location-transparent process communication -- a process on Node A can send messages to a process on Node B using the same syntax as local messaging. Clusters enable horizontal scaling, fault tolerance through geographic distribution, and shared state via distributed ETS or CRDTs.

Node discovery can be manual, DNS-based, or use libraries like `libcluster` for automatic topology management.

## Context in Prismatic

The Prismatic Platform is designed for clustered deployment on Fly.io. PubSub messages propagate across nodes automatically, LiveView connections survive node restarts through session recovery, and agent workloads distribute across cluster members. The platform uses `libcluster` with Fly.io DNS strategy for automatic node discovery in production.

## Key Characteristics

- **Location Transparency**: Same message-passing syntax for local and remote processes
- **Automatic Discovery**: `libcluster` handles node join/leave events
- **Distributed PubSub**: Phoenix.PubSub propagates across all cluster nodes
- **Split-Brain Protection**: Strategies for handling network partitions

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine enabling distributed clustering
- [PubSub](@/glossary/pubsub.md) - Messaging system that spans cluster nodes
- [Fly.io](@/glossary/fly-io.md) - Deployment platform hosting the cluster
- [Process Isolation](@/glossary/process-isolation.md) - Per-process fault boundaries in cluster

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
- [Technologies](@/technologies/_index.md) - Technology stack
