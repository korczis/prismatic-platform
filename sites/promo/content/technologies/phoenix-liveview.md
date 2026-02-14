+++
title = "Phoenix LiveView"
weight = 11
[extra]
category = "web-framework"
description = "Server-rendered real-time user interfaces without the complexity of client-side JavaScript frameworks"
url = "https://hexdocs.pm/phoenix_live_view/"
version = "1.0+"
icon = "liveview"
color = "orange"
+++

## Overview

[Phoenix](@/glossary/phoenix.md) [LiveView](@/glossary/liveview.md) is the real-time UI technology that powers all Prismatic Platform dashboards. It enables rich, interactive user experiences by maintaining a persistent [WebSocket](@/glossary/websocket.md) connection between the server and browser, rendering HTML on the server and efficiently patching the DOM with minimal data transfer.

The Prismatic Platform uses LiveView extensively for its security monitoring dashboards, agent status displays, [EASM](@/glossary/easm.md) (External [Attack Surface](@/glossary/attack-surface.md) Management) interfaces, and compliance assessment tools. LiveView eliminates the need for a separate JavaScript frontend framework while delivering real-time updates, form validation, and interactive data exploration.

LiveView's integration with Phoenix [PubSub](@/glossary/pubsub.md) enables multi-user real-time collaboration features where changes made by one user are instantly visible to all connected users -- critical for the platform's team-based security operations.

## Key Features

- **Server-Side Rendering**: HTML rendered on the server, minimal JavaScript client
- **Real-Time Updates**: Automatic DOM patching through WebSocket connection
- **Streams**: Efficient rendering of large collections without full re-render
- **Components**: Function and stateful components for modular UI
- **Uploads**: Built-in file upload handling with progress tracking
- **JS Hooks**: Client-side JavaScript interop for third-party libraries

## Platform Integration

LiveView powers all interactive dashboards across the platform.

```elixir
# Prismatic Perimeter EASM Dashboard
defmodule PrismaticWeb.PerimeterLive.Index do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "perimeter:updates")
    end

    {:ok, assign(socket,
      assets: PrismaticPerimeter.list_assets(),
      security_rating: PrismaticPerimeter.current_rating(),
      page_title: "Perimeter Dashboard"
    )}
  end

  @impl true
  def handle_info({:asset_discovered, asset}, socket) do
    {:noreply, stream_insert(socket, :assets, asset)}
  end
end
```

## Configuration

```elixir
config :prismatic_web, PrismaticWeb.Endpoint,
  live_view: [signing_salt: "generated_salt"],
  pubsub_server: PrismaticWeb.PubSub
```

## Related Technologies

- [Phoenix Framework](@/technologies/phoenix.md) - The base web framework
- [Phoenix PubSub](@/technologies/pubsub.md) - Real-time messaging backbone
- [WebSockets](@/technologies/websockets.md) - Transport [protocol](@/glossary/protocol.md)
- [Alpine.js](@/technologies/alpinejs.md) - Client-side interactivity complement
- [TailwindCSS](@/technologies/tailwindcss.md) - UI styling framework

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - All LiveView dashboards
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - EASM LiveView interfaces
