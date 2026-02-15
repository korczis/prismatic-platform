+++
title = "Cluster"
weight = 12
[extra]
category = "infrastructure"
description = "Distributed Erlang cluster enabling transparent process communication and fault tolerance across multiple nodes."
related_terms = ["beam", "distributed-system", "fly-io", "process-isolation", "consensus-algorithm", "pubsub", "cluster"]
+++

## Definition

A cluster in the Erlang/Elixir context is a group of connected [BEAM](@/glossary/beam.md) virtual machine nodes that can transparently communicate via [message passing](@/glossary/message-passing.md). Distributed Erlang provides location-transparent process communication -- a process on Node A can send messages to a process on Node B using exactly the same syntax as local messaging (`send(pid, message)`). The receiving process cannot distinguish whether the message came from a local or remote process. This transparency enables horizontal scaling, fault tolerance through geographic distribution, and shared state via distributed ETS, CRDTs, or libraries like Horde.

Unlike microservice architectures where services communicate through HTTP, gRPC, or message queues, Erlang clusters communicate through the native Erlang distribution protocol -- a persistent TCP connection between nodes that carries Erlang terms directly. This eliminates serialization overhead for inter-node communication and allows the full spectrum of OTP patterns (GenServer calls, supervisor trees, monitors, links) to work transparently across node boundaries. A [supervisor](@/glossary/supervisor.md) on one node can monitor a process on another node; a GenServer call from Node A to a process on Node B looks identical to a local call.

Node discovery can be manual (configuring node names directly), DNS-based (resolving a DNS record to a list of node addresses), or use libraries like `libcluster` for automatic topology management. In cloud environments, `libcluster` provides strategies for Kubernetes, Fly.io, EC2, and other platforms that automatically discover peer nodes and form clusters without manual configuration.

## Cluster Architecture

```
+------------------+     Erlang Distribution     +------------------+
|   Node A         |  <----------------------->  |   Node B         |
|   (fly-a.internal)                             |   (fly-b.internal)
|                  |                              |                  |
|  [Agent 1]       |     transparent             |  [Agent 3]       |
|  [Agent 2]       |     message passing         |  [Agent 4]       |
|  [LiveView 1]    |                              |  [LiveView 2]    |
|  [Storage ETS]   |                              |  [Storage ETS]   |
|                  |                              |                  |
|  Phoenix.PubSub -+--- broadcast across cluster -+- Phoenix.PubSub |
+------------------+                              +------------------+
         |                                                 |
         v                                                 v
+------------------+                              +------------------+
|   PostgreSQL     |  <--- shared database --->   |   PostgreSQL     |
|   (primary)      |                              |   (replica)      |
+------------------+                              +------------------+
```

## Node Discovery with libcluster

`libcluster` provides automatic node discovery and cluster formation:

```elixir
# config/runtime.exs
config :libcluster,
  topologies: [
    fly_io: [
      strategy: Cluster.Strategy.DNSPoll,
      config: [
        polling_interval: 5_000,
        query: "prismatic.internal",
        node_basename: "prismatic"
      ]
    ]
  ]

# For development (local nodes)
config :libcluster,
  topologies: [
    local: [
      strategy: Cluster.Strategy.Epmd,
      config: [
        hosts: [:"prismatic@localhost"]
      ]
    ]
  ]
```

| Strategy | Environment | Discovery Method |
|----------|-------------|-----------------|
| **DNSPoll** | Fly.io, Kubernetes | Poll DNS record for node addresses |
| **Kubernetes** | Kubernetes | Query K8s API for pod endpoints |
| **Epmd** | Development | Connect to known node names |
| **Gossip** | LAN | UDP multicast for peer discovery |
| **EC2** | AWS | Query EC2 API for tagged instances |

## Distributed Process Patterns

### Distributed PubSub

[Phoenix.PubSub](@/glossary/pubsub.md) automatically propagates messages across cluster nodes:

```elixir
# Broadcasting on Node A -- all subscribers on ALL nodes receive the message
Phoenix.PubSub.broadcast(Prismatic.PubSub, "security:alerts", {:new_alert, alert})

# Subscribing on Node B -- receives broadcasts from any node
Phoenix.PubSub.subscribe(Prismatic.PubSub, "security:alerts")

# In a LiveView on Node B
def handle_info({:new_alert, alert}, socket) do
  {:noreply, assign(socket, alerts: [alert | socket.assigns.alerts])}
end
```

### Distributed Process Registry (Horde)

Horde provides a distributed process registry and DynamicSupervisor:

```elixir
defmodule DistributedAgentRegistry do
  use Horde.Registry

  def start_link(opts) do
    Horde.Registry.start_link(__MODULE__, [keys: :unique, members: :auto], opts)
  end

  def init(opts) do
    Horde.Registry.init(opts)
  end

  # Register an agent process -- visible across all cluster nodes
  def register_agent(agent_id, pid) do
    Horde.Registry.register(__MODULE__, agent_id, pid)
  end

  # Lookup an agent -- finds it regardless of which node it runs on
  def find_agent(agent_id) do
    case Horde.Registry.lookup(__MODULE__, agent_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end
end
```

## Network Partition Handling

Network partitions (split-brain scenarios) are the primary challenge in distributed systems. The cluster must handle the case where nodes cannot communicate:

| Strategy | Behavior | Trade-off |
|----------|----------|-----------|
| **Majority wins** | Partition with majority of nodes continues; minority shuts down | Data safety, but minority nodes unavailable |
| **Accept all writes** | Both partitions continue independently; reconcile on heal | Availability, but potential data conflicts |
| **Read-only minority** | Minority partition serves reads but rejects writes | Partial availability with data safety |
| **Manual intervention** | Alert operators; require human decision | Maximum safety, minimum automation |

```elixir
# Monitoring node connections for partition detection
Node.monitor(:node_b@hostname, true)

# Handle node disconnect
def handle_info({:nodedown, node}, state) do
  Logger.warning("Node disconnected", node: node)
  {:noreply, handle_partition(node, state)}
end

# Handle node reconnect
def handle_info({:nodeup, node}, state) do
  Logger.info("Node reconnected", node: node)
  {:noreply, handle_heal(node, state)}
end
```

## Implementation in Prismatic Platform

The Prismatic Platform is designed for clustered deployment on [Fly.io](@/glossary/fly-io.md), with the following distributed capabilities:

- **Automatic Node Discovery**: `libcluster` with Fly.io DNS strategy discovers peer nodes automatically. New instances join the cluster within seconds of starting.
- **Distributed PubSub**: [Phoenix.PubSub](@/glossary/pubsub.md) messages propagate across all cluster nodes automatically. Security alerts, quality events, and agent status updates are visible platform-wide.
- **[LiveView](@/glossary/liveview.md) Session Recovery**: LiveView connections can survive node restarts through session recovery mechanisms. Users experience brief reconnections rather than lost state.
- **Agent Workload Distribution**: [Agent](@/glossary/agent.md) processes can be distributed across cluster members using Horde, enabling horizontal scaling of agent execution capacity.
- **PrismaticSupervisor**: The `prismatic_supervisor` app provides pluggable backends -- ETS for single-node development and Horde for multi-node production clusters.
- **Distributed ETS**: Certain read-heavy data (agent specifications, quality rules) can be replicated across nodes using distributed ETS for local-speed access.
- **[Consensus](@/glossary/consensus-algorithm.md) for Coordination**: Cluster-wide operations (quality gate enforcement, agent scheduling) use consensus mechanisms to ensure consistent decision-making across nodes.

## Cluster Sizing Considerations

| Factor | Consideration |
|--------|--------------|
| **Node count** | More nodes increase fault tolerance but add coordination overhead |
| **Message volume** | High PubSub broadcast rates multiply across nodes |
| **State distribution** | Horde processes need time to redistribute after node changes |
| **Network latency** | Inter-node latency affects GenServer call performance |
| **Memory per node** | Each node holds its own process heaps; total memory = nodes * per-node |
| **Split-brain risk** | More nodes increase probability of partial partition |

## Cluster vs. Microservices

| Aspect | Erlang Cluster | Microservices |
|--------|---------------|---------------|
| **Communication** | Native Erlang distribution (TCP) | HTTP/gRPC/message queues |
| **Serialization** | None (native terms) | JSON/protobuf/msgpack |
| **Process Model** | Shared (transparent across nodes) | Isolated (separate deployments) |
| **Deployment** | Single codebase, multiple instances | Separate codebases per service |
| **Latency** | Sub-millisecond inter-node | Milliseconds to seconds |
| **Complexity** | OTP handles distribution | Service mesh, API gateway, load balancer |
| **Consistency** | Strong (distributed monitors/links) | Eventual (distributed transactions hard) |

## Best Practices

**Use libcluster for Discovery**: Never hardcode node names. Use `libcluster` with environment-appropriate strategies (DNSPoll for Fly.io, Kubernetes API for K8s, Epmd for development) to handle node discovery automatically.

**Monitor Node Connections**: Subscribe to `:nodeup` and `:nodedown` events to detect partition scenarios early. Implement health checks that verify cluster membership state.

**Design for Partition**: Assume network partitions will happen and design state management accordingly. Use CRDTs (Horde) for data that must be available during partitions, and PostgreSQL for data requiring strong consistency.

**Minimize Cross-Node State**: Prefer stateless nodes with shared database backends over heavy cross-node state synchronization. PubSub broadcasts are cheap; distributed state coordination is expensive.

## Use Cases

- **High Availability**: Running multiple BEAM nodes behind a load balancer so that individual node failures do not cause service outages
- **Horizontal Scaling**: Adding nodes to handle increased agent execution workload or LiveView connection volume
- **Geographic Distribution**: Deploying nodes in multiple regions for lower latency to geographically distributed users
- **Rolling Deployments**: Deploying new releases to nodes one at a time while maintaining service availability through the remaining nodes

## Related Concepts

- [BEAM](@/glossary/beam.md) - Virtual machine enabling distributed clustering
- [Distributed System](@/glossary/distributed-system.md) - General distributed systems theory and challenges
- [Fly.io](@/glossary/fly-io.md) - Deployment platform hosting the production cluster
- [Process Isolation](@/glossary/process-isolation.md) - Per-process fault boundaries extend across cluster
- [PubSub](@/glossary/pubsub.md) - Messaging system that spans cluster nodes automatically
- [Consensus Algorithm](@/glossary/consensus-algorithm.md) - Agreement protocols for cluster-wide decisions
- [CAP Theorem](@/glossary/cap-theorem.md) - Fundamental constraint on distributed system properties
- [Eventual Consistency](@/glossary/eventual-consistency.md) - Consistency model for distributed data
- [Load Balancing](@/glossary/load-balancing.md) - Distributing requests across cluster nodes
- [Docker](@/glossary/docker.md) - Container platform for consistent node deployment

## See Also

- [Architecture](@/architecture/_index.md) - Platform distributed architecture
- [Technologies](@/technologies/_index.md) - Distributed Erlang and clustering technology
- [Capabilities](@/capabilities/_index.md) - Horizontal scaling and fault tolerance capabilities
