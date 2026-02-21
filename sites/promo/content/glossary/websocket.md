+++
title = "WebSocket"
weight = 21
[extra]
category = "technology"
description = "Full-duplex communication protocol enabling persistent bidirectional connections over HTTP"
related_terms = ["phoenix", "liveview", "channel", "pubsub", "server-sent-events"]
+++

## Definition

WebSocket is a communication protocol standardized as RFC 6455 that provides full-duplex, persistent, bidirectional message exchange between a client and server over a single TCP connection. Unlike HTTP's request-response model where each interaction requires a new connection (or reuses one through keep-alive with strict request-then-response ordering), WebSocket establishes a long-lived connection through which either party can send messages at any time, independently and simultaneously. This architectural shift from pull-based polling to push-based messaging enables real-time applications---live dashboards, collaborative editors, chat systems, streaming data feeds, and interactive gaming---that would be impractical or inefficient with traditional HTTP.

The WebSocket protocol was designed to be complementary to HTTP rather than a replacement. It reuses HTTP's infrastructure (ports 80 and 443, proxy traversal, TLS support) by starting every WebSocket connection as a standard HTTP request that is then "upgraded" to the WebSocket protocol through a handshake mechanism. This design ensures compatibility with existing web infrastructure---firewalls, load balancers, and CDNs that understand HTTP can typically pass through WebSocket upgrade requests without modification. Once upgraded, the connection operates over raw TCP with minimal framing overhead (as little as 2 bytes per frame), providing dramatically lower latency than HTTP polling or long-polling approaches.

The protocol supports both text and binary message types, enabling applications to transmit structured data (JSON, MessagePack, Protocol Buffers) alongside raw binary payloads (images, audio, video) over the same connection. Built-in ping/pong frames provide connection health monitoring, and close frames enable graceful connection teardown with status codes and reason phrases.

## Handshake Process

Every WebSocket connection begins with an HTTP upgrade handshake that transitions the connection from HTTP to the WebSocket protocol:

```
Client Request:
GET /socket/websocket HTTP/1.1
Host: prismatic.example.com
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Key: ***REMOVED***
Sec-WebSocket-Version: 13
Sec-WebSocket-Protocol: phoenix

Server Response:
HTTP/1.1 101 Switching Protocols
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=
Sec-WebSocket-Protocol: phoenix
```

| Step | Description | Protocol |
|------|-------------|----------|
| **1. HTTP Request** | Client sends GET with `Upgrade: websocket` header | HTTP/1.1 |
| **2. Server Validation** | Server verifies `Sec-WebSocket-Key` and capabilities | HTTP/1.1 |
| **3. 101 Response** | Server responds with `101 Switching Protocols` | HTTP/1.1 |
| **4. Protocol Switch** | Connection upgrades from HTTP to WebSocket | WebSocket |
| **5. Bidirectional** | Both parties can send messages independently | WebSocket |

The `Sec-WebSocket-Key` / `Sec-WebSocket-Accept` exchange prevents caching proxies from mistaking WebSocket traffic for cacheable HTTP responses. The key is a random base64 value, and the accept is its SHA-1 hash concatenated with a magic GUID, proving the server understands the WebSocket protocol.

## Frame Format

WebSocket messages are transmitted as frames with a lightweight binary header:

| Field | Size | Description |
|-------|------|-------------|
| **FIN** | 1 bit | Final fragment flag (1 = last frame of message) |
| **RSV1-3** | 3 bits | Reserved for extensions (compression) |
| **Opcode** | 4 bits | Frame type (text, binary, close, ping, pong) |
| **MASK** | 1 bit | Masking flag (required for client-to-server) |
| **Payload Length** | 7/16/64 bits | Message size (7-bit, 16-bit extended, or 64-bit extended) |
| **Masking Key** | 0 or 32 bits | XOR mask for payload (client-to-server only) |
| **Payload** | Variable | Application data |

Frame opcodes define the message type:

| Opcode | Type | Purpose |
|--------|------|---------|
| `0x0` | Continuation | Fragment of a multi-frame message |
| `0x1` | Text | UTF-8 encoded text data |
| `0x2` | Binary | Raw binary data |
| `0x8` | Close | Connection close with status code |
| `0x9` | Ping | Connection health check (client or server) |
| `0xA` | Pong | Response to ping |

The minimal frame overhead (2-14 bytes depending on payload size and masking) is a significant advantage over HTTP, where headers alone typically consume 200-800 bytes per request. For applications sending many small messages (real-time updates, telemetry, keystrokes), this overhead reduction translates directly into higher throughput and lower latency.

## Connection Lifecycle Management

Production WebSocket deployments require robust lifecycle management to handle network instability, server restarts, and client disconnections:

```elixir
# Phoenix Socket configuration with lifecycle management
defmodule PrismaticWeb.UserSocket do
  use Phoenix.Socket

  channel "security:*", PrismaticWeb.SecurityChannel
  channel "assets:*", PrismaticWeb.AssetChannel
  channel "quality:*", PrismaticWeb.QualityChannel

  @impl true
  def connect(%{"token" => token}, socket, _connect_info) do
    case Phoenix.Token.verify(PrismaticWeb.Endpoint, "user", token, max_age: 86_400) do
      {:ok, user_id} ->
        {:ok, assign(socket, :user_id, user_id)}
      {:error, _reason} ->
        :error
    end
  end

  @impl true
  def id(socket), do: "user_socket:#{socket.assigns.user_id}"
end
```

| Lifecycle Event | Phoenix Handling | Client Recovery |
|----------------|-----------------|-----------------|
| **Connection Loss** | Process terminates, resources freed | Automatic reconnection with backoff |
| **Server Restart** | Graceful close frames sent to clients | Client detects close, reconnects |
| **Heartbeat Timeout** | Server closes inactive connections | Client sends periodic heartbeats |
| **Authentication Expiry** | Server closes with 4001 status | Client refreshes token, reconnects |
| **Topic Leave** | Channel process terminates | Client can rejoin topic |

Phoenix's WebSocket transport includes built-in heartbeat management (default 30-second intervals), automatic reconnection with exponential backoff in the JavaScript client, and topic rejoin on reconnection. This means temporary network disruptions are handled transparently without application-level reconnection logic.

## WebSocket vs Alternatives

| Technology | Direction | Latency | Complexity | Use Case |
|-----------|-----------|---------|------------|----------|
| **WebSocket** | Bidirectional | Lowest | Medium | Real-time interactive apps |
| **[SSE](@/glossary/server-sent-events.md)** | Server-to-client only | Low | Low | Live feeds, notifications |
| **HTTP Polling** | Client-initiated | High (interval) | Low | Simple status checks |
| **HTTP Long-Polling** | Server-held | Medium | Medium | Fallback for WebSocket |
| **gRPC Streaming** | Bidirectional | Low | High | Microservice communication |

[Server-Sent Events](@/glossary/server-sent-events.md) (SSE) are a simpler alternative when only server-to-client push is needed, using standard HTTP with automatic reconnection and event IDs. WebSocket is necessary when the client also needs to send messages to the server (interactive dashboards, collaborative editing, bidirectional command channels).

## Security Considerations

| Concern | Mitigation |
|---------|------------|
| **Authentication** | Validate tokens during handshake (`connect/3` callback) |
| **Authorization** | Check permissions per-channel in `join/3` callback |
| **Origin Validation** | Verify `Origin` header to prevent cross-site hijacking |
| **[TLS](@/glossary/tls.md)** | Use `wss://` (WebSocket Secure) for encryption |
| **Rate Limiting** | Apply [rate limits](@/glossary/rate-limiting.md) per-connection and per-message |
| **Message Size** | Configure maximum frame size to prevent memory exhaustion |
| **CSRF** | WebSocket handshake is not subject to CORS; use token-based auth |

## Context in Prismatic

The Prismatic Platform leverages WebSockets extensively through [Phoenix Channels](@/glossary/channel.md) and [LiveView](@/glossary/liveview.md), making WebSocket the foundational transport for all real-time features.

**Phoenix Channel Transport**: Phoenix manages WebSocket connections as the primary transport for its [Channel](@/glossary/channel.md) abstraction. Each WebSocket connection can multiplex multiple topic subscriptions, allowing a single connection to simultaneously receive security alerts, asset discovery updates, and quality metric changes. The Phoenix JavaScript client handles connection lifecycle (heartbeats, reconnection, topic rejoin) automatically.

**LiveView Real-Time UI**: [LiveView](@/glossary/liveview.md) dashboards at `/perimeter`, `/perimeter/assets`, `/perimeter/compliance`, and `/perimeter/easm` use WebSocket connections to push server-rendered HTML diffs to the browser in real-time. When a security rating changes, an asset is discovered, or a compliance score updates, the server pushes only the changed DOM fragments over the existing WebSocket connection, providing real-time updates without page reloads or client-side state management.

**Distributed Broadcasting**: WebSocket connections on individual nodes receive events through [PubSub](@/glossary/pubsub.md), which propagates messages across [cluster](@/glossary/cluster.md) nodes. A security alert generated on one node reaches all connected WebSocket clients across all nodes through PubSub-backed broadcasting.

**Connection Architecture**:

```
Browser --- wss:// ---> Phoenix Endpoint
                          |
                    WebSocket Transport
                          |
                    Socket Handler (auth)
                          |
                  +-------+-------+
                  |       |       |
            Channel A  Channel B  Channel C
            (security) (assets)  (quality)
                  |       |       |
                PubSub (distributed across cluster nodes)
```

**Performance Characteristics**:

| Metric | Value | Notes |
|--------|-------|-------|
| **Connections per node** | 100,000+ | Limited by BEAM process count |
| **Message latency** | <1ms (local), <5ms (cross-node) | Via PubSub distribution |
| **Heartbeat interval** | 30 seconds | Configurable per socket |
| **Reconnect backoff** | 1s, 2s, 5s, 10s (max) | Exponential with cap |
| **Frame overhead** | 2-14 bytes | Minimal vs HTTP's 200-800 bytes |

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Web framework managing WebSocket connections and transport layer
- [LiveView](@/glossary/liveview.md) - Server-rendered UI using WebSocket for real-time DOM updates
- [Channel](@/glossary/channel.md) - Phoenix abstraction for multiplexed topic-based communication over WebSocket
- [PubSub](@/glossary/pubsub.md) - Distributed message broadcasting powering WebSocket event delivery
- [Server-Sent Events](@/glossary/server-sent-events.md) - Simpler unidirectional alternative to WebSocket
- [Socket.IO](@/glossary/socket-io.md) - Alternative real-time library with WebSocket transport
- [TLS](@/glossary/tls.md) - Encryption layer for secure WebSocket connections (wss://)
- [Rate Limiting](@/glossary/rate-limiting.md) - Traffic control applied to WebSocket messages
- [Cluster](@/glossary/cluster.md) - Multi-node deployment with distributed WebSocket broadcasting
- [GraphQL](@/glossary/graphql.md) - API layer using WebSocket for subscription delivery

## See Also

- [Architecture](@/architecture/_index.md) - Platform real-time communication architecture
- [Technologies](@/technologies/_index.md) - Communication technology stack
- [Apps](@/apps/_index.md) - Applications using WebSocket for real-time features

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)