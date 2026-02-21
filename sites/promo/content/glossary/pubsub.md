+++
title = "PubSub"
weight = 15
[extra]
category = "architecture"
description = "Publish-subscribe messaging system enabling decoupled communication between processes and distributed nodes."
related_terms = ["phoenix", "liveview", "telemetry", "message-passing", "channel", "cluster", "graphql", "redis"]
+++

## Definition

PubSub (Publish-Subscribe) is a messaging pattern in which publishers emit messages to named topics without knowledge of who will receive them, and subscribers register interest in specific topics without knowledge of who produces messages on those topics. This fundamental decoupling---publishers and subscribers interact only through the topic namespace, never directly---is one of the most powerful architectural patterns for building scalable, maintainable [distributed systems](@/glossary/distributed-system.md). Adding new consumers requires no changes to publishers, and adding new producers requires no changes to consumers, enabling independent evolution of system components.

Phoenix.PubSub is the Elixir ecosystem's production implementation of this pattern, designed specifically for the [BEAM](@/glossary/beam.md) virtual machine's concurrent process model. It provides both local (single-node) and distributed (multi-node) message delivery through pluggable adapter backends. On a single node, messages are delivered through direct Erlang process messaging with sub-millisecond latency. Across a [cluster](@/glossary/cluster.md) of connected nodes, messages are automatically propagated to all subscribers on all nodes, with the distribution mechanism abstracted behind the adapter interface. The default `Phoenix.PubSub.PG2` adapter uses Erlang's built-in process groups for zero-dependency distributed messaging, while the `Phoenix.PubSub.Redis` adapter uses [Redis](@/glossary/redis.md) Pub/Sub for environments where Erlang node clustering is not feasible.

The PubSub pattern differs from point-to-point messaging (where a message goes to exactly one recipient) and from request-response (where a sender waits for a reply). PubSub delivers each message to every subscriber on the topic---this fan-out characteristic makes it ideal for event notification, state synchronization, and broadcasting scenarios where multiple independent consumers need to react to the same event.

## Phoenix.PubSub Architecture

Phoenix.PubSub is structured as a supervision tree with pluggable adapters:

```
Phoenix.PubSub Supervisor
    |
    +-- Local PubSub (ETS-backed registry)
    |       |-- Topic -> [pid1, pid2, pid3, ...]  (subscriber registry)
    |       |-- Fast local delivery via send/2
    |
    +-- Adapter (distribution layer)
            |-- PG2: Erlang process groups (default)
            |-- Redis: Redis Pub/Sub channels
            |-- Custom: Any adapter implementing the behaviour
```

| Component | Responsibility | Implementation |
|-----------|---------------|----------------|
| **Registry** | Map topics to subscriber PIDs | ETS table (concurrent reads) |
| **Local Dispatch** | Deliver messages to local subscribers | Erlang `send/2` to each PID |
| **Adapter** | Propagate messages to other nodes | PG2 (Erlang) or Redis |
| **Supervisor** | Manage lifecycle and fault tolerance | OTP Supervisor tree |

```elixir
# PubSub configuration in config.exs
config :prismatic_web, PrismaticWeb.PubSub,
  name: PrismaticWeb.PubSub,
  adapter: Phoenix.PubSub.PG2,
  pool_size: System.schedulers_online()

# Starting PubSub in application supervision tree
children = [
  {Phoenix.PubSub, name: PrismaticWeb.PubSub}
]
```

## Topic Subscription Patterns

Topics are string-based identifiers that organize messages into logical streams. Phoenix.PubSub supports flexible topic naming conventions:

```elixir
# Subscribe to topics
Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:alerts")
Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "assets:discovery:example.com")
Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "quality:metrics")

# Publish to topics
Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "security:alerts", %{
  event: "new_vulnerability",
  severity: :critical,
  asset: "example.com",
  timestamp: DateTime.utc_now()
})

# Receiving messages (in any Elixir process)
def handle_info(%{event: "new_vulnerability"} = alert, state) do
  Logger.warning("Critical vulnerability: #{alert.asset}")
  {:noreply, update_dashboard(state, alert)}
end
```

| Topic Convention | Example | Purpose |
|-----------------|---------|---------|
| `"domain:event"` | `"security:alerts"` | Domain-scoped event stream |
| `"domain:resource:id"` | `"assets:rating:abc123"` | Resource-specific events |
| `"domain:action:target"` | `"discovery:progress:example.com"` | Action tracking |
| `"system:category"` | `"system:health"` | Platform-level events |
| `"user:id:events"` | `"user:42:notifications"` | Per-user event streams |

## Broadcast vs Direct Send

Phoenix.PubSub provides two primary message delivery mechanisms:

```elixir
# Broadcast: delivers to ALL subscribers on the topic (fan-out)
Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "security:alerts", payload)

# Broadcast from a specific node (excludes the broadcasting node)
Phoenix.PubSub.broadcast_from(PrismaticWeb.PubSub, self(), "security:alerts", payload)

# Direct send: delivers to a single process (point-to-point)
Phoenix.PubSub.direct_broadcast(PrismaticWeb.PubSub, node(), "user:42:inbox", payload)
```

| Function | Delivery | Scope | Use Case |
|----------|----------|-------|----------|
| `broadcast/3` | All subscribers | All nodes | Event notification, state sync |
| `broadcast!/3` | All subscribers (raises on error) | All nodes | Critical events |
| `broadcast_from/4` | All except sender | All nodes | Avoid echo in collaborative scenarios |
| `broadcast_from!/4` | All except sender (raises) | All nodes | Critical non-echo events |
| `direct_broadcast/4` | All subscribers on specific node | Single node | Node-targeted operations |

## Distributed PubSub Across Nodes

In a multi-node [cluster](@/glossary/cluster.md), Phoenix.PubSub automatically propagates messages to subscribers on all connected nodes. The distribution mechanism depends on the adapter:

```
Node A                    Node B                    Node C
+------------------+     +------------------+     +------------------+
| PubSub           |     | PubSub           |     | PubSub           |
|  "security:*"    |     |  "security:*"    |     |  "security:*"    |
|   -> pid_a1      |     |   -> pid_b1      |     |   -> pid_c1      |
|   -> pid_a2      |     |   -> pid_b2      |     |   -> pid_c2      |
+--------+---------+     +--------+---------+     +--------+---------+
         |                        |                        |
         +------------ PG2 / Redis Distribution -----------+
         |                        |                        |
    broadcast("security:alerts", payload)
         |                        |                        |
    pid_a1 receives          pid_b1 receives          pid_c1 receives
    pid_a2 receives          pid_b2 receives          pid_c2 receives
```

| Adapter | Distribution Mechanism | Pros | Cons |
|---------|----------------------|------|------|
| **PG2** (default) | Erlang process groups via EPMD | Zero dependencies, lowest latency | Requires Erlang clustering |
| **Redis** | Redis Pub/Sub channels | No Erlang clustering needed | Redis dependency, higher latency |
| **Custom** | Any implementation | Flexible (Kafka, NATS, etc.) | Development effort |

The PG2 adapter is preferred when Erlang nodes can form a cluster (connected via EPMD), as it provides the lowest latency and requires no external dependencies. The [Redis](@/glossary/redis.md) adapter is used in environments where Erlang clustering is not feasible (e.g., container orchestration without node discovery).

## Integration with Phoenix Channels

[Phoenix Channels](@/glossary/channel.md) are built directly on top of Phoenix.PubSub. When a Channel broadcasts a message, it publishes to a PubSub topic. When a client subscribes to a Channel, the Channel process subscribes to the corresponding PubSub topic:

```elixir
# Channel broadcast (internally uses PubSub)
broadcast(socket, "rating_updated", %{grade: "A", score: 850})
# Equivalent to:
# Phoenix.PubSub.broadcast(PubSub, "security:#{asset_id}", ...)

# LiveView subscription to PubSub topic
def mount(_params, _session, socket) do
  if connected?(socket) do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:alerts")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "quality:metrics")
  end
  {:ok, socket}
end

def handle_info(%{event: "rating_updated"} = msg, socket) do
  {:noreply, assign(socket, :current_rating, msg.rating)}
end
```

This integration means that [LiveView](@/glossary/liveview.md) processes, [Channel](@/glossary/channel.md) processes, GenServers, and any other Elixir process can all participate in the same PubSub topic space, enabling seamless communication between different types of server-side components.

## Event-Driven Architecture Patterns

PubSub enables several event-driven architecture patterns within the platform:

**Event Notification**: Components publish events when state changes occur, and interested components react to those events independently:

```elixir
# Publisher: Asset scanner
def complete_scan(domain, results) do
  save_results(results)
  Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "assets:scans", %{
    event: "scan_complete",
    domain: domain,
    asset_count: length(results.assets),
    timestamp: DateTime.utc_now()
  })
end

# Subscriber 1: Dashboard updates
def handle_info(%{event: "scan_complete"} = msg, socket) do
  {:noreply, update_asset_count(socket, msg)}
end

# Subscriber 2: Compliance recalculation
def handle_info(%{event: "scan_complete"} = msg, state) do
  trigger_compliance_check(msg.domain)
  {:noreply, state}
end

# Subscriber 3: Notification service
def handle_info(%{event: "scan_complete"} = msg, state) do
  notify_subscribers(msg.domain, msg.asset_count)
  {:noreply, state}
end
```

**State Synchronization**: Multiple components maintain consistent views of shared state through PubSub event propagation.

**CQRS Integration**: Command handlers publish domain events through PubSub, and query-side projections subscribe to build read-optimized views. This aligns with the platform's [event sourcing](@/glossary/event-sourcing.md) patterns.

## Performance Characteristics

| Metric | Local Delivery | Distributed (PG2) | Distributed (Redis) |
|--------|---------------|-------------------|---------------------|
| **Latency** | <0.1ms | 1-5ms | 5-15ms |
| **Throughput** | 1M+ msg/s | 100K+ msg/s | 50K+ msg/s |
| **Subscribers per topic** | 100,000+ | 100,000+ (per node) | 100,000+ (per node) |
| **Topics** | Unlimited | Unlimited | Limited by Redis memory |
| **Ordering** | FIFO per publisher | Best-effort | Best-effort |

Local delivery is nearly instantaneous because it uses Erlang's native `send/2` mechanism---a direct memory write to the subscriber process's mailbox with no serialization, no network hop, and no intermediate buffering. Distributed delivery adds network latency proportional to the cluster's network topology.

## Context in Prismatic

Phoenix.PubSub is the primary inter-component communication mechanism in the Prismatic Platform, serving as the nervous system that connects independent subsystems without direct coupling.

**LiveView Dashboard Updates**: All LiveView dashboards subscribe to PubSub topics for real-time updates. When a security rating changes in the Perimeter module, the change is published to a PubSub topic, and every connected dashboard displaying that rating receives the update and re-renders the affected component.

**Agent Coordination**: The 434 AIAD agents use PubSub for broadcasting state changes, coordination signals, and health status updates across the platform. Agent lifecycle events (start, stop, error, recovery) are published to agent-specific topics.

**Telemetry Event Distribution**: The platform's [observability](@/glossary/observability.md) system publishes telemetry events through PubSub, enabling monitoring components to subscribe to performance metrics, error rates, and health indicators without polling.

**Cross-Module Integration**: PubSub enables loose coupling between umbrella applications. The Perimeter module publishes asset discovery events, the Compliance module subscribes and triggers compliance assessments, and the Dashboard module subscribes and updates visualizations---none of these modules have direct dependencies on each other.

**Event Flow Architecture**:

```
Asset Scanner --> PubSub("assets:discovery") --> Dashboard LiveView
                                              --> Compliance Engine
                                              --> Notification Service
                                              --> Audit Logger

Rating Engine --> PubSub("security:ratings") --> Dashboard LiveView
                                              --> Alert Manager
                                              --> Historical Tracker

Agent System  --> PubSub("agents:lifecycle") --> Health Monitor
                                              --> Dashboard LiveView
                                              --> Evolution Engine
```

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Framework providing the PubSub implementation
- [Channel](@/glossary/channel.md) - Real-time communication layer built on top of PubSub
- [LiveView](@/glossary/liveview.md) - Server-rendered UI that subscribes to PubSub for real-time updates
- [Message Passing](@/glossary/message-passing.md) - Lower-level Erlang process communication that PubSub builds upon
- [Redis](@/glossary/redis.md) - Alternative PubSub distribution backend for non-clustered deployments
- [Cluster](@/glossary/cluster.md) - Multi-node deployment with automatic PubSub distribution
- [Distributed System](@/glossary/distributed-system.md) - Architecture pattern requiring decoupled inter-node communication
- [WebSocket](@/glossary/websocket.md) - Transport delivering PubSub messages to browser clients
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern using PubSub for domain event propagation
- [GraphQL](@/glossary/graphql.md) - API layer using PubSub for subscription delivery via Absinthe
- [Observability](@/glossary/observability.md) - Monitoring system consuming PubSub telemetry events
- [Stream Processing](@/glossary/stream-processing.md) - Data processing pipelines fed by PubSub events

## See Also

- [Architecture](@/architecture/_index.md) - Platform event-driven architecture and messaging patterns
- [Technologies](@/technologies/_index.md) - Communication technology stack
- [Apps](@/apps/_index.md) - Applications using PubSub for inter-component communication

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)