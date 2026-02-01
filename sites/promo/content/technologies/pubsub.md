+++
title = "Phoenix PubSub"
weight = 75
[extra]
category = "protocol"
description = "Distributed publish-subscribe system for real-time messaging across processes and cluster nodes"
url = "https://hexdocs.pm/phoenix_pubsub/"
version = "2.1+"
icon = "pubsub"
color = "orange"
+++

## Overview

Phoenix PubSub is the distributed messaging system that connects all real-time components of the Prismatic Platform. It enables processes to subscribe to topics and receive messages when events occur, providing the communication backbone for LiveView updates, agent notifications, security alerts, and cross-application event propagation.

The Prismatic Platform uses PubSub for real-time dashboard updates (security rating changes, new vulnerability discoveries), agent coordination (task distribution, status broadcasting), and system-wide event notification (deployment events, quality gate results). PubSub's distributed nature means events published on one cluster node are automatically delivered to subscribers on all nodes.

PubSub supports multiple adapters -- the platform uses the PG2 adapter for distributed Erlang clusters on Fly.io and the Redis adapter as an alternative for environments without Distributed Erlang.

## Key Features

- **Topic-Based**: Hierarchical topic routing with pattern matching
- **Distributed**: Automatic message propagation across cluster nodes
- **Process Integration**: Subscribe from any Elixir/Erlang process
- **Multiple Adapters**: PG2 (default), Redis, custom adapters
- **Broadcast**: One-to-many message delivery
- **Direct Send**: Targeted message delivery to specific subscribers

## Platform Integration

PubSub connects all real-time components across the platform.

```elixir
# Publishing security events
defmodule PrismaticPerimeter.Events do
  @pubsub PrismaticWeb.PubSub

  def broadcast_rating_change(domain, old_rating, new_rating) do
    Phoenix.PubSub.broadcast(@pubsub, "perimeter:#{domain}", %{
      event: :rating_changed,
      domain: domain,
      old_rating: old_rating,
      new_rating: new_rating,
      timestamp: DateTime.utc_now()
    })
  end
end

# Subscribing in LiveView
def mount(_params, _session, socket) do
  if connected?(socket) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "perimeter:updates")
  end
  {:ok, socket}
end
```

## Configuration

```elixir
# PubSub configuration
config :prismatic_web, PrismaticWeb.PubSub,
  adapter: Phoenix.PubSub.PG2,
  name: PrismaticWeb.PubSub,
  pool_size: System.schedulers_online()
```

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Real-time UI subscriber
- [WebSockets](@/technologies/websockets.md) - Browser transport
- [Redis](@/technologies/redis.md) - Alternative PubSub adapter
- [GenServer](@/technologies/genserver.md) - Process subscribers

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - PubSub event hub
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security event publisher
