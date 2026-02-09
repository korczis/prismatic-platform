+++
title = "PubSub"
weight = 15
[extra]
category = "architecture"
description = "Publish-subscribe messaging system enabling decoupled communication between processes and distributed nodes."
related_terms = ["phoenix", "liveview", "telemetry", "message-passing", "channel", "cluster", "graphql", "redis"]
+++

## Definition

PubSub (Publish-Subscribe) is a messaging pattern where publishers broadcast messages to topics without knowledge of subscribers, and subscribers receive messages from topics of interest without knowledge of publishers. Phoenix.PubSub implements this pattern for Elixir applications, supporting both local and distributed (multi-node) messaging via pluggable adapters.

The pattern enables loose coupling between system components, as publishers and subscribers interact only through named topics.

## Context in Prismatic

Phoenix.PubSub is the primary inter-component communication mechanism in the Prismatic Platform. LiveView dashboards subscribe to real-time update topics for security ratings, asset discovery results, and quality metrics. Agent coordination uses PubSub for broadcasting state changes across the platform. The Telemetry system publishes events that monitoring components subscribe to for real-time observability.

## Key Characteristics

- **Topic-Based**: Messages are routed through named string topics
- **Distributed**: Automatically propagates across Erlang cluster nodes
- **Decoupled**: Publishers and subscribers have zero direct knowledge of each other
- **Real-Time**: Sub-millisecond local delivery, low-latency distributed delivery

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Framework providing PubSub implementation
- [LiveView](@/glossary/liveview.md) - Real-time UI updated via PubSub
- [Telemetry](@/glossary/telemetry.md) - Observability system using event broadcasting
- [Message Passing](@/glossary/message-passing.md) - Lower-level process communication

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
