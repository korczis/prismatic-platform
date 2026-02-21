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

## Erlang Distribution Protocol

The Erlang distribution protocol is the backbone of all inter-node communication. Understanding its mechanics is essential for building reliable clustered systems.

When two BEAM nodes connect, they perform a handshake that includes cookie verification (a shared secret ensuring only authorized nodes can join the cluster), capability negotiation, and node name exchange. Once connected, a persistent TCP connection is maintained between the nodes for the lifetime of the cluster membership. This connection carries all messages, monitor signals, and link notifications between the two nodes.

The protocol encodes Erlang terms in the External Term Format (ETF), a binary serialization format native to the BEAM. Because both the sender and receiver run the same virtual machine, no schema negotiation or format conversion is needed -- terms are serialized on one side and deserialized on the other with perfect fidelity. This includes complex data structures like maps, tuples, binaries, and even references to processes and ports.

```elixir
# Connecting nodes programmatically
Node.connect(:"prismatic@fly-b.internal")

# Verifying cluster membership
Node.list()
# => [:"prismatic@fly-b.internal", :"prismatic@fly-c.internal"]

# Spawning a process on a remote node
Node.spawn(:"prismatic@fly-b.internal", fn ->
  IO.puts("Running on #{Node.self()}")
end)

# Making a GenServer call to a process on a remote node
GenServer.call({AgentWorker, :"prismatic@fly-b.internal"}, :status)
```

| Protocol Feature | Description | Performance Impact |
|-----------------|-------------|-------------------|
| **Persistent TCP** | Single long-lived connection per node pair | Zero connection overhead per message |
| **ETF Encoding** | Native binary term serialization | Microsecond serialization, no schema overhead |
| **Cookie Auth** | Shared secret for cluster membership | One-time handshake cost |
| **Net Ticktime** | Periodic heartbeat to detect node failure | Configurable detection latency (default 60s) |
| **Large Message Fragmentation** | Automatic splitting of large terms | Prevents head-of-line blocking |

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

### Global Process Registration

For singleton processes that must exist exactly once across the entire cluster, Erlang's `:global` module provides cluster-wide registration:

```elixir
defmodule ClusterCoordinator do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: {:global, __MODULE__})
  end

  def get_coordinator do
    case :global.whereis_name(__MODULE__) do
      :undefined -> {:error, :not_running}
      pid -> {:ok, pid}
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

### Partition Detection and Recovery

Robust partition handling requires multiple layers of detection. The BEAM's net ticktime mechanism provides basic node-down detection, but application-level health checks add finer-grained awareness:

```elixir
defmodule ClusterHealthMonitor do
  use GenServer

  @check_interval :timer.seconds(10)

  def init(_opts) do
    :net_kernel.monitor_nodes(true, node_type: :visible)
    schedule_health_check()
    {:ok, %{nodes: MapSet.new(), partitioned: MapSet.new()}}
  end

  def handle_info({:nodeup, node, _info}, state) do
    Logger.info("Node joined cluster", node: node)
    new_state = %{state | nodes: MapSet.put(state.nodes, node)}
    {:noreply, reconcile_after_heal(node, new_state)}
  end

  def handle_info({:nodedown, node, _info}, state) do
    Logger.warning("Node left cluster", node: node)
    new_state = %{state |
      nodes: MapSet.delete(state.nodes, node),
      partitioned: MapSet.put(state.partitioned, node)
    }
    {:noreply, new_state}
  end

  defp reconcile_after_heal(node, state) do
    if MapSet.member?(state.partitioned, node) do
      Logger.info("Reconciling state after partition heal", node: node)
      %{state | partitioned: MapSet.delete(state.partitioned, node)}
    else
      state
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @check_interval)
  end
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

**Tune Net Ticktime**: The default net ticktime of 60 seconds may be too slow for detecting node failures in latency-sensitive environments. Reduce it for faster detection, but ensure the value is high enough to tolerate temporary network jitter without false positives.

**Use Fly.io Private Networking**: On Fly.io, use the `.internal` DNS addresses and IPv6 private networking for inter-node communication. This avoids exposing Erlang distribution ports to the public internet and reduces latency compared to public IP routing.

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

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)