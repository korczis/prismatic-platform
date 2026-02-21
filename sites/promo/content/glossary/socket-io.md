+++
title = "Socket.IO"
weight = 20
[extra]
category = "technology"
description = "Real-time bidirectional event-based communication library providing automatic transport fallback, reconnection, and room-based broadcasting across client and server."
related_terms = ["websocket", "channel", "phoenix", "pubsub", "server-sent-events", "endpoint", "liveview"]
+++

## Definition

Socket.IO is a JavaScript library that enables real-time, bidirectional, event-based communication between web clients and servers. Originally created by Guillermo Rauch in 2010, Socket.IO abstracts over multiple transport mechanisms -- beginning with HTTP long-polling and upgrading to [WebSocket](@/glossary/websocket.md) when available -- providing reliable real-time connectivity even in environments where raw WebSocket connections are blocked by proxies or firewalls. The library implements its own protocol layer on top of Engine.IO (its transport abstraction) and adds features absent from the WebSocket specification: automatic reconnection with exponential backoff, packet buffering during disconnection, multiplexing through namespaces, and room-based broadcasting.

Socket.IO operates on an event-driven model where both client and server can emit named events with arbitrary payloads, receiving acknowledgement callbacks for request-response patterns. The server component runs on Node.js, while client libraries exist for JavaScript, Swift, Java, C++, Dart, and Python. A critical architectural distinction is that Socket.IO is not a WebSocket implementation -- it is a higher-level protocol that uses WebSocket as one of its transports. A plain WebSocket client cannot connect to a Socket.IO server without implementing the Engine.IO handshake and Socket.IO packet framing.

The library's adoption peaked in the Node.js ecosystem before alternatives like Phoenix Channels, gRPC streaming, and native WebSocket APIs reduced its dominance. However, Socket.IO remains widely deployed in production systems requiring broad browser compatibility and transport fallback guarantees.

## Implementation in Prismatic Platform

The Prismatic Platform does not use Socket.IO directly. Instead, it leverages [Phoenix Channels](@/glossary/channel.md), which provide equivalent real-time bidirectional communication with superior performance characteristics on the [BEAM](@/glossary/beam.md) virtual machine. Phoenix Channels handle each connection as an isolated BEAM process, enabling millions of concurrent connections without the single-threaded bottleneck inherent in Node.js Socket.IO servers. The platform's real-time dashboards, agent status feeds, and [LiveView](@/glossary/liveview.md) interfaces all operate through Phoenix's native socket infrastructure configured at the [Endpoint](@/glossary/endpoint.md) level.

Understanding Socket.IO remains relevant for the platform because many external systems and third-party integrations use Socket.IO for their real-time APIs, and the Prismatic intelligence pipeline may need to consume Socket.IO event streams from monitored targets during [EASM](@/glossary/easm.md) reconnaissance.

## Protocol Architecture

Socket.IO's protocol consists of two layers working in concert. Engine.IO handles transport negotiation and connection lifecycle, while Socket.IO handles event routing, namespaces, and rooms.

| Layer | Responsibility | Transport Options |
|-------|---------------|-------------------|
| **Engine.IO** | Transport abstraction, handshake, heartbeat | HTTP long-polling, WebSocket, WebTransport |
| **Socket.IO** | Event routing, namespaces, rooms, acknowledgements | Runs over Engine.IO |
| **Application** | Business logic event handlers | Emits/listens to named events |

The connection lifecycle proceeds through distinct phases:

1. **Handshake**: Client sends HTTP request to `/socket.io/` endpoint; server responds with session ID and available transports
2. **Polling**: Initial communication uses HTTP long-polling for maximum compatibility
3. **Upgrade**: If WebSocket is available, an upgrade probe is sent and the transport switches transparently
4. **Heartbeat**: Periodic ping/pong frames detect connection health; missed heartbeats trigger reconnection
5. **Disconnect**: Graceful or timeout-based disconnection with optional reconnection

## Comparison with Phoenix Channels

For systems built on the BEAM, [Phoenix Channels](@/glossary/channel.md) provide a more natural and performant alternative to Socket.IO. The architectural differences are significant.

| Feature | Socket.IO (Node.js) | Phoenix Channels (Elixir) |
|---------|---------------------|--------------------------|
| **Concurrency Model** | Single-threaded event loop | Per-connection BEAM process |
| **Connection Limit** | ~10K per instance (practical) | ~2M per instance (demonstrated) |
| **Transport** | Engine.IO (polling + WebSocket) | WebSocket with longpoll fallback |
| **Broadcasting** | In-memory or Redis adapter | [PubSub](@/glossary/pubsub.md) with distributed node support |
| **Fault Isolation** | One crash can affect event loop | Process crash isolated to single connection |
| **State Management** | Server-side session maps | Per-process GenServer state |
| **Scaling** | Requires Redis/sticky sessions | Native BEAM distribution across [cluster](@/glossary/cluster.md) nodes |
| **Protocol** | Custom Engine.IO + Socket.IO | Phoenix Socket protocol |

Phoenix Channels achieve higher connection density because each connection is a lightweight BEAM process (approximately 2KB initial heap) rather than a JavaScript object sharing the Node.js event loop. Broadcasting leverages [PubSub](@/glossary/pubsub.md) with optional distributed backends, avoiding the Redis dependency that Socket.IO requires for multi-instance deployments.

## Core Features

Socket.IO provides several features that distinguish it from raw WebSocket usage:

**Automatic Reconnection**: When a connection drops, the client automatically attempts to reconnect with configurable exponential backoff. During disconnection, events are buffered and delivered upon reconnection, preventing data loss during transient network failures.

**Namespaces**: A single physical connection can be multiplexed into multiple logical channels (namespaces), each with independent event handlers, middleware, and authentication. This reduces connection overhead when an application needs separate communication channels for different concerns.

**Rooms**: Within a namespace, sockets can join and leave named rooms, enabling targeted broadcasting to subsets of connected clients. A chat application might use rooms for individual conversations; a monitoring dashboard might use rooms for different metric categories.

**Acknowledgements**: Events can include callback functions that the receiver invokes to confirm receipt or return response data, implementing request-response semantics over the bidirectional channel.

**Binary Support**: Socket.IO handles binary data (ArrayBuffer, Blob, Buffer) transparently, encoding it alongside JSON payloads without manual serialization.

## Scaling Patterns

Socket.IO's single-threaded nature requires horizontal scaling strategies for production deployments:

```javascript
// Socket.IO with Redis adapter for multi-instance scaling
const { Server } = require("socket.io");
const { createAdapter } = require("@socket.io/redis-adapter");
const { createClient } = require("redis");

const io = new Server(3000);

const pubClient = createClient({ url: "redis://localhost:6379" });
const subClient = pubClient.duplicate();

Promise.all([pubClient.connect(), subClient.connect()]).then(() => {
  io.adapter(createAdapter(pubClient, subClient));
});

// Events broadcast across all instances via Redis pub/sub
io.on("connection", (socket) => {
  socket.join("monitoring");
  socket.on("metric", (data) => {
    io.to("monitoring").emit("metric:update", data);
  });
});
```

In contrast, Phoenix Channels scale through native BEAM distribution without external dependencies:

```elixir
# Phoenix Channel - scales natively across cluster nodes
defmodule PrismaticWeb.MonitoringChannel do
  use Phoenix.Channel

  def join("monitoring:" <> _scope, _params, socket) do
    {:ok, socket}
  end

  def handle_in("metric", payload, socket) do
    broadcast!(socket, "metric:update", payload)
    {:noreply, socket}
  end
end
```

## Security Considerations

Socket.IO connections require careful security configuration, particularly in intelligence platforms where data sensitivity is high:

| Concern | Socket.IO Approach | Phoenix Equivalent |
|---------|-------------------|-------------------|
| **Authentication** | Middleware on connection handshake | `connect/3` callback in Socket module |
| **Authorization** | Namespace middleware | `join/3` callback in Channel module |
| **CORS** | `cors` option in server config | Endpoint CORS [Plug](@/glossary/plug.md) configuration |
| **Rate Limiting** | Custom middleware or `socket.io-ratelimit` | [Rate Limiting](@/glossary/rate-limiting.md) plugs |
| **TLS** | Reverse proxy or Node.js `https` | [TLS](@/glossary/tls.md) at Endpoint or load balancer |
| **Input Validation** | Manual event payload validation | Pattern matching on `handle_in` |

## Performance Characteristics

Socket.IO's performance profile differs substantially from raw WebSocket and Phoenix Channel implementations:

| Metric | Socket.IO | Raw WebSocket | Phoenix Channels |
|--------|-----------|---------------|-----------------|
| **Handshake Overhead** | 2-3 HTTP requests + upgrade | Single HTTP upgrade | Single HTTP upgrade |
| **Latency (median)** | ~5ms (after upgrade) | ~1ms | ~1-2ms |
| **Memory per Connection** | ~30KB (Node.js object) | ~10KB | ~2-3KB (BEAM process) |
| **Max Connections (single)** | ~10K practical | ~50K practical | ~2M demonstrated |
| **CPU per Broadcast** | O(n) with adapter overhead | O(n) | O(n) with PubSub optimization |

The initial HTTP polling phase adds latency to Socket.IO connections that raw WebSocket and Phoenix Channel connections avoid. Once upgraded to WebSocket transport, the per-message latency difference is minimal, but the per-connection memory overhead remains significantly higher in Node.js.

## Related Terms

- [WebSocket](@/glossary/websocket.md) - Transport protocol used by Socket.IO after upgrade
- [Channel](@/glossary/channel.md) - Phoenix's native real-time communication abstraction
- [PubSub](@/glossary/pubsub.md) - Distributed broadcasting mechanism used by Phoenix Channels
- [LiveView](@/glossary/liveview.md) - Server-rendered real-time UI built on Phoenix sockets
- [Endpoint](@/glossary/endpoint.md) - Phoenix entry point configuring socket connections
- [Server-Sent Events](@/glossary/server-sent-events.md) - Alternative unidirectional real-time transport
- [Phoenix](@/glossary/phoenix.md) - Framework providing Channel-based real-time communication
- [Cluster](@/glossary/cluster.md) - BEAM distribution enabling multi-node Channel scaling
- [Rate Limiting](@/glossary/rate-limiting.md) - Protection mechanism for real-time connections
- [TLS](@/glossary/tls.md) - Transport encryption for socket connections

## See Also

- [Architecture](@/architecture/_index.md) - Platform real-time communication architecture
- [Technologies](@/technologies/_index.md) - Full technology stack comparison

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)