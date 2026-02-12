+++
title = "Server-Sent Events"
weight = 22
[extra]
category = "technology"
description = "HTTP-based protocol for unidirectional real-time server-to-client event streaming"
related_terms = ["websocket", "phoenix", "liveview", "pubsub", "stream-processing"]
+++

## Definition

Server-Sent Events (SSE) is a web standard enabling servers to push real-time updates to clients over a persistent HTTP connection. Unlike WebSockets which provide bidirectional communication, SSE is unidirectional (server to client only) and uses standard HTTP, making it simpler to implement, cache, and proxy. SSE supports automatic reconnection, event IDs for resumption, and named event types.

## Context in Prismatic

While the Prismatic Platform primarily uses WebSockets via Phoenix LiveView for interactive dashboards, SSE is available as a lightweight alternative for API consumers that need streaming updates without full bidirectional channels. The Prismatic API can stream long-running operation results (such as EASM asset discovery scans) using SSE, allowing clients to receive progressive results without polling.

## Key Characteristics

- **Unidirectional Streaming**: Server pushes events to client over a single HTTP connection without client-side messages
- **Automatic Reconnection**: Built-in browser reconnection with Last-Event-ID header for seamless resumption
- **HTTP Compatible**: Works through standard HTTP infrastructure including proxies, load balancers, and CDNs

## Related Terms

- [WebSocket](@/glossary/websocket.md) - Bidirectional alternative for interactive communication
- [Phoenix](@/glossary/phoenix.md) - Framework supporting both SSE and WebSocket transports
- [PubSub](@/glossary/pubsub.md) - Internal message distribution feeding SSE streams
- [Stream Processing](@/glossary/stream-processing.md) - Backend pipeline producing events for SSE delivery

## See Also

- [Technologies](@/technologies/_index.md) - Communication protocol options
- [Architecture](@/architecture/_index.md) - Real-time data delivery patterns
