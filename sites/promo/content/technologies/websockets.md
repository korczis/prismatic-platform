+++
title = "WebSockets"
weight = 72
[extra]
category = "protocol"
description = "Full-duplex communication protocol enabling persistent real-time data exchange between client and server"
url = "https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API"
version = "RFC 6455"
icon = "websocket"
color = "blue"
+++

## Overview

WebSockets provide the real-time communication backbone for the Prismatic Platform, enabling persistent bidirectional connections between browsers and the [Phoenix](@/glossary/phoenix.md) server. Every [LiveView](@/glossary/liveview.md) dashboard, real-time agent status display, and security monitoring interface relies on [WebSocket](@/glossary/websocket.md) connections to receive instant updates without polling.

The Prismatic Platform leverages Phoenix Channels atop WebSockets for structured real-time messaging with topic-based routing. When a security scan discovers a new vulnerability, when an agent changes status, or when a compliance score updates, the information is pushed to all connected clients through WebSocket channels in milliseconds.

The [BEAM](@/glossary/beam.md)'s lightweight process model means each WebSocket connection is handled by a dedicated process consuming only ~2KB of memory, enabling the platform to maintain tens of thousands of concurrent real-time connections on modest hardware.

## Key Features

- **Full-Duplex**: Simultaneous bidirectional data transmission
- **Persistent Connection**: Single TCP connection maintained for the session
- **Low Latency**: Sub-millisecond message delivery after connection
- **Binary Frames**: Support for text and binary message formats
- **HTTP Upgrade**: Initial HTTP handshake with [protocol](@/glossary/protocol.md) upgrade
- **Heartbeat**: Keep-alive mechanism for connection monitoring

## Platform Integration

WebSockets power all real-time features through Phoenix Channels.

```elixir
defmodule PrismaticWeb.SecurityChannel do
  use PrismaticWeb, :channel

  def join("security:" <> domain, _params, socket) do
    send(self(), :send_initial_state)
    {:ok, assign(socket, :domain, domain)}
  end

  def handle_info(:send_initial_state, socket) do
    rating = PrismaticPerimeter.current_rating(socket.assigns.domain)
    push(socket, "security_update", %{rating: rating})
    {:noreply, socket}
  end

  def handle_info({:vulnerability_found, vuln}, socket) do
    push(socket, "new_vulnerability", vuln)
    {:noreply, socket}
  end
end
```

## Configuration

```elixir
# WebSocket endpoint configuration
socket "/live", Phoenix.LiveView.Socket,
  websocket: [
    connect_info: [:peer_data, :uri, :x_headers],
    timeout: 45_000
  ]

socket "/socket", PrismaticWeb.UserSocket,
  websocket: [timeout: 45_000],
  longpoll: false
```

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Uses WebSockets for real-time UI
- [Phoenix PubSub](@/technologies/pubsub.md) - Message distribution
- [Phoenix Framework](@/technologies/phoenix.md) - [Channel](@/glossary/channel.md) implementation
- [Nginx](@/technologies/nginx.md) - WebSocket proxy support

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - All real-time interfaces
