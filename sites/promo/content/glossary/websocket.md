+++
title = "WebSocket"
weight = 21
[extra]
category = "technology"
description = "Full-duplex communication protocol enabling persistent bidirectional connections over HTTP"
related_terms = ["phoenix", "liveview", "channel", "pubsub", "server-sent-events"]
+++

## Definition

WebSocket is a communication protocol providing full-duplex, persistent connections between client and server over a single TCP connection. Unlike HTTP's request-response model, WebSockets allow both parties to send messages at any time, enabling real-time features like live updates, collaborative editing, and streaming data. The connection begins as an HTTP upgrade handshake before switching to the WebSocket protocol.

## Context in Prismatic

The Prismatic Platform leverages WebSockets extensively through Phoenix Channels and LiveView. The Phoenix framework manages WebSocket connections with built-in heartbeating, reconnection, and multiplexed topic subscriptions. LiveView dashboards at `/perimeter` and other routes use WebSocket connections to push real-time security rating updates, asset discovery results, and quality metric changes to the browser without page reloads.

## Key Characteristics

- **Full-Duplex Communication**: Server and client can send messages simultaneously without polling
- **Persistent Connection**: Single long-lived connection replaces repeated HTTP requests for real-time data
- **Phoenix Integration**: Phoenix Channels provide topic-based pub/sub over WebSocket with automatic reconnection

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Web framework managing WebSocket connections
- [LiveView](@/glossary/liveview.md) - Server-rendered UI using WebSocket for real-time updates
- [Channel](@/glossary/channel.md) - Phoenix abstraction for multiplexed WebSocket communication
- [PubSub](@/glossary/pubsub.md) - Distributed message broadcasting powering Channel events

## See Also

- [Technologies](@/technologies/_index.md) - Real-time communication stack
- [Architecture](@/architecture/_index.md) - Platform communication patterns
