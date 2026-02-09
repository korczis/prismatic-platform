+++
title = "Channel"
weight = 15
[extra]
category = "architecture"
description = "Phoenix abstraction for real-time bidirectional communication over WebSockets between server and clients."
related_terms = ["phoenix", "pubsub", "liveview", "genserver", "graphql"]
+++

## Definition

A Phoenix Channel provides real-time, bidirectional communication between server and connected clients over WebSockets. Channels organize communication into topics, where clients join topics and exchange messages with the server and other clients. Each channel is a GenServer process, inheriting OTP fault tolerance and state management capabilities.

Channels support presence tracking (who is connected), broadcasting (server-to-all-clients), and push messaging (server-to-specific-client).

## Context in Prismatic

Phoenix Channels power the real-time features of the Prismatic Platform's web dashboard. Security event streams, asset discovery progress updates, and quality metric changes are broadcast through channels to connected LiveView clients. The platform's distributed architecture leverages PubSub-backed channels to synchronize real-time state across cluster nodes.

## Key Characteristics

- **Topic-Based**: Clients join specific topics for targeted communication
- **Bidirectional**: Both server and client can initiate message exchange
- **Presence Tracking**: Built-in tracking of connected users and their metadata
- **Fault Tolerant**: Each channel connection is a supervised OTP process

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Framework providing Channel implementation
- [PubSub](@/glossary/pubsub.md) - Message routing backing channel broadcasts
- [LiveView](@/glossary/liveview.md) - Server-rendered UI using channel-like connections
- [GenServer](@/glossary/genserver.md) - OTP behavior underlying channel processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
