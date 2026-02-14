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

[Phoenix](@/glossary/phoenix.md) PubSub is the distributed messaging system that connects all real-time components of the Prismatic Platform. It enables processes to subscribe to topics and receive messages when events occur, providing the communication backbone for [LiveView](@/technologies/phoenix-liveview.md) updates, agent notifications, security alerts, and cross-application event propagation.

The Prismatic Platform uses PubSub for real-time dashboard updates ([security rating](@/glossary/security-rating.md) changes, new vulnerability discoveries), agent coordination (task distribution, status broadcasting), system-wide event notification (deployment events, quality gate results), and search index synchronization (keeping [Meilisearch](@/technologies/meilisearch.md) current when data changes). PubSub's distributed nature means events published on one cluster node are automatically delivered to subscribers on all nodes, which is essential for the platform's multi-node deployment on [Fly.io](@/technologies/flyio.md).

PubSub supports multiple adapters -- the platform uses the PG2 adapter for distributed Erlang clusters on Fly.io and the [Redis](@/technologies/redis.md) adapter as an alternative for environments without Distributed Erlang. The adapter is selected at configuration time, and the publishing/subscribing API remains identical regardless of the backend.

## Key Features

- **Topic-Based Routing**: Hierarchical topic strings with pattern-based subscription for fine-grained event filtering
- **Distributed by Default**: Automatic message propagation across all connected cluster nodes
- **Process Integration**: Any [Elixir](@/glossary/elixir.md)/Erlang process can subscribe, not just LiveView -- GenServers, Tasks, and agents all participate
- **Multiple Adapters**: PG2 (default for Distributed Erlang), Redis (for non-EPMD environments), and custom adapters
- **Broadcast**: One-to-many message delivery from a single publish call to all subscribers on all nodes
- **Direct Send**: Targeted message delivery to specific subscribers when broadcast is too broad
- **Zero Configuration**: Works out of the box with PG2 in a clustered [BEAM](@/glossary/beam.md) deployment

## Platform Integration

PubSub connects all real-time components across the platform. Events flow from publishers (security scanners, agent coordinators, [data pipeline](@/glossary/data-pipeline.md)s) to subscribers (LiveView processes, search indexers, notification handlers).

```elixir
# Publishing security events from the Perimeter module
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

  def broadcast_finding(domain, finding) do
    Phoenix.PubSub.broadcast(@pubsub, "perimeter:findings", %{
      event: :new_finding,
      domain: domain,
      finding: finding,
      severity: finding.severity
    })
  end
end
```

LiveView processes subscribe on mount and handle incoming messages to update the UI in real-time:

```elixir
# Subscribing in a LiveView dashboard
defmodule PrismaticWeb.PerimeterDashboardLive do
  use PrismaticWeb, :live_view

  def mount(%{"domain" => domain}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "perimeter:#{domain}")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "perimeter:findings")
    end

    {:ok, assign(socket, domain: domain, rating: load_rating(domain))}
  end

  def handle_info(%{event: :rating_changed, new_rating: rating}, socket) do
    {:noreply, assign(socket, :rating, rating)}
  end

  def handle_info(%{event: :new_finding, finding: finding}, socket) do
    {:noreply, update(socket, :findings, &[finding | &1])}
  end
end
```

Non-LiveView subscribers also participate -- the search index synchronizer subscribes to data change events to keep Meilisearch current:

```elixir
defmodule PrismaticStorage.Search.IndexSync do
  use GenServer

  def init(_) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "agents:changes")
    {:ok, %{}}
  end

  def handle_info(%{event: :agent_updated, agent: agent}, state) do
    PrismaticStorage.Search.MeilisearchAdapter.index_document("agents", agent)
    {:noreply, state}
  end
end
```

## Configuration

```elixir
# PubSub configuration with PG2 adapter for clustered deployment
config :prismatic_web, PrismaticWeb.PubSub,
  adapter: Phoenix.PubSub.PG2,
  name: PrismaticWeb.PubSub,
  pool_size: System.schedulers_online()
```

## Best Practices

- **Use specific topic strings** -- `"perimeter:example.com"` is better than `"perimeter"` to reduce message volume per subscriber
- **Always guard subscriptions with `connected?/1`** in LiveView -- subscribing during static render causes errors
- **Keep messages small** -- broadcast the event type and an identifier, let the subscriber fetch full data if needed
- **Handle unknown messages** -- add a catch-all `handle_info/2` clause to avoid crashing on unexpected events
- **Use PubSub for cross-application coordination** -- it is the canonical way for umbrella apps to communicate without direct dependencies

## Related Technologies

- [Phoenix LiveView](@/technologies/phoenix-liveview.md) - Primary consumer of PubSub events for real-time UI
- [WebSockets](@/technologies/websockets.md) - Browser-side transport for PubSub-driven updates
- [Redis](@/technologies/redis.md) - Alternative PubSub adapter for non-Distributed-Erlang environments
- [GenServer](@/technologies/genserver.md) - Process subscribers that react to PubSub events

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - PubSub event hub and LiveView subscriber host
- [prismatic_perimeter](@/apps/prismatic-perimeter.md) - Security event publisher for rating and finding changes
- [prismatic_agents](@/apps/prismatic-agents.md) - Agent status broadcasting and coordination
