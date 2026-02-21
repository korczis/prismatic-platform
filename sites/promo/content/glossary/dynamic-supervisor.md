+++
title = "DynamicSupervisor"
weight = 28
[extra]
category = "otp"
description = "OTP supervisor that starts child processes on demand at runtime, enabling dynamic process creation for agents, sessions, and task workers."
related_terms = ["supervisor", "fault-tolerance", "agent", "process-isolation", "registry-otp", "dynamic-supervisor"]
+++

## Definition

DynamicSupervisor is an [OTP](@/glossary/supervisor.md) behavior for supervising processes that are started dynamically at runtime rather than declared statically in a supervision tree. Unlike a standard Supervisor that starts a fixed set of children at boot time and maintains that set for the lifetime of the application, DynamicSupervisor begins with zero children and spawns them on demand via `DynamicSupervisor.start_child/2`. Children can be started, stopped, and restarted independently throughout the system's lifetime.

This pattern addresses a fundamental challenge in concurrent systems: the number of concurrent activities is often unknown at compile time and changes continuously during operation. Web socket connections arrive and depart. User sessions begin and end. Background jobs are enqueued and completed. Agent instances are spawned for specific tasks and terminated when those tasks finish. In all of these cases, the system needs a supervisor that can manage a variable number of child processes, providing the same fault-tolerance guarantees as a static supervisor while accommodating dynamic workloads.

DynamicSupervisor enforces the `:one_for_one` restart strategy exclusively -- each child is independent, and the failure of one child does not affect any other child. This makes DynamicSupervisor ideal for homogeneous pools of workers where each worker handles an independent unit of work. For heterogeneous children with dependencies, the standard Supervisor with strategies like `:one_for_all` or `:rest_for_one` is more appropriate.

## DynamicSupervisor vs. Static Supervisor

| Characteristic | Static Supervisor | DynamicSupervisor |
|---------------|------------------|-------------------|
| **Child Definition** | Fixed list at init time | Added dynamically via `start_child/2` |
| **Initial Children** | All children started at boot | Zero children at boot |
| **Restart Strategy** | `:one_for_one`, `:one_for_all`, `:rest_for_one` | `:one_for_one` only |
| **Child Count** | Fixed (known at compile time) | Variable (changes at runtime) |
| **Use Case** | Core services, infrastructure | Workers, sessions, agents, connections |
| **Memory at Idle** | Fixed (all children running) | Minimal (no children until needed) |
| **Supervision Spec** | Declarative child list in `init/1` | Empty `init/1`, children added later |

## Implementation

### Basic DynamicSupervisor

```elixir
defmodule AgentDynamicSupervisor do
  use DynamicSupervisor

  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl DynamicSupervisor
  def init(_opts) do
    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_children: 500,
      max_restarts: 100,
      max_seconds: 60
    )
  end

  @spec start_agent(map()) :: DynamicSupervisor.on_start_child()
  def start_agent(agent_spec) do
    child_spec = {AgentWorker, agent_spec}
    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  @spec stop_agent(pid()) :: :ok | {:error, :not_found}
  def stop_agent(pid) do
    DynamicSupervisor.terminate_child(__MODULE__, pid)
  end

  @spec count_agents() :: non_neg_integer()
  def count_agents do
    %{active: count} = DynamicSupervisor.count_children(__MODULE__)
    count
  end
end
```

### Worker Process with Child Spec

```elixir
defmodule AgentWorker do
  use GenServer, restart: :transient

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(agent_spec) do
    GenServer.start_link(__MODULE__, agent_spec)
  end

  @impl GenServer
  def init(agent_spec) do
    state = %{
      spec: agent_spec,
      status: :initializing,
      started_at: DateTime.utc_now()
    }

    {:ok, state, {:continue, :initialize}}
  end

  @impl GenServer
  def handle_continue(:initialize, state) do
    case load_agent_configuration(state.spec) do
      {:ok, config} ->
        {:noreply, %{state | status: :running, config: config}}

      {:error, reason} ->
        {:stop, {:initialization_failed, reason}, state}
    end
  end
end
```

## Configuration Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| **`:strategy`** | atom | `:one_for_one` | Only `:one_for_one` is supported |
| **`:max_children`** | integer or `:infinity` | `:infinity` | Maximum number of concurrent children |
| **`:max_restarts`** | integer | 3 | Maximum restarts within `max_seconds` window |
| **`:max_seconds`** | integer | 5 | Time window for restart counting |
| **`:extra_arguments`** | list | `[]` | Additional arguments prepended to child start args |

## Implementation in Prismatic Platform

DynamicSupervisors are used throughout the Prismatic Platform for runtime process management across multiple architectural layers:

- **Agent Execution Layer**: The platform's 434 AIAD [agents](@/glossary/agent.md) are spawned under DynamicSupervisors. When an agent task is triggered, a new agent worker process is started under the DynamicSupervisor. When the task completes, the process terminates cleanly. If the agent crashes mid-task, the DynamicSupervisor restarts it according to its child spec.
- **Session Management**: Each user session (including [LiveView](@/glossary/liveview.md) connections) runs as a process under a DynamicSupervisor. Session count scales from zero to thousands based on active users.
- **Investigation Workflows**: OSINT investigation workflows spawn parallel worker processes for concurrent intelligence gathering. Each data source query runs as an independent child of a DynamicSupervisor.
- **[Broadway](@/glossary/broadway.md) Processing**: Broadway's internal architecture uses DynamicSupervisors for managing processor and batcher processes that scale with message volume.
- **PrismaticSupervisor**: The `prismatic_supervisor` app uses DynamicSupervisors with pluggable backends (ETS for development, Horde for production clustering) to manage domain-specific supervision trees.
- **Task Workers**: Parallel quality gate checks, security scans, and compliance assessments spawn task processes under DynamicSupervisors for concurrent execution.

## Integration with Registry

DynamicSupervisors commonly pair with an OTP [Registry](@/glossary/registry-otp.md) for named process lookup:

```elixir
defmodule AgentManager do
  def start_agent(agent_id, spec) do
    child_spec = {AgentWorker, Map.put(spec, :id, agent_id)}

    case DynamicSupervisor.start_child(AgentDynamicSupervisor, child_spec) do
      {:ok, pid} ->
        Registry.register(AgentRegistry, agent_id, %{started: DateTime.utc_now()})
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        {:ok, pid}

      error ->
        error
    end
  end

  def find_agent(agent_id) do
    case Registry.lookup(AgentRegistry, agent_id) do
      [{pid, _meta}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end
end
```

## Scaling and Resource Management

DynamicSupervisors provide built-in mechanisms for controlling resource consumption:

| Mechanism | Purpose | Configuration |
|-----------|---------|---------------|
| **max_children** | Prevent unbounded process creation | Set to match available resources |
| **max_restarts / max_seconds** | Prevent restart storms | Tune based on expected failure rate |
| **Transient restart** | Don't restart processes that exit normally | `restart: :transient` in child spec |
| **Temporary restart** | Never restart child | `restart: :temporary` in child spec |
| **Count monitoring** | Track active child count | `DynamicSupervisor.count_children/1` |
| **Which children** | List all active children | `DynamicSupervisor.which_children/1` |

## Distributed DynamicSupervisor (Horde)

For [clustered](@/glossary/cluster.md) deployments, the Horde library provides a distributed DynamicSupervisor that distributes children across cluster nodes:

```elixir
# Horde distributes children across cluster nodes
defmodule DistributedAgentSupervisor do
  use Horde.DynamicSupervisor

  def start_link(opts) do
    Horde.DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    Horde.DynamicSupervisor.init(
      strategy: :one_for_one,
      members: :auto,
      distribution_strategy: Horde.UniformDistribution
    )
  end

  # Children are automatically distributed across cluster nodes
  # If a node goes down, its children are restarted on surviving nodes
  def start_agent(spec) do
    Horde.DynamicSupervisor.start_child(__MODULE__, {AgentWorker, spec})
  end
end
```

## Testing DynamicSupervisors

```elixir
defmodule AgentDynamicSupervisorTest do
  use ExUnit.Case, async: true

  setup do
    start_supervised!({AgentDynamicSupervisor, []})
    :ok
  end

  test "starts and stops agent processes" do
    {:ok, pid} = AgentDynamicSupervisor.start_agent(%{type: :scanner})
    assert Process.alive?(pid)
    assert AgentDynamicSupervisor.count_agents() == 1

    :ok = AgentDynamicSupervisor.stop_agent(pid)
    refute Process.alive?(pid)
    assert AgentDynamicSupervisor.count_agents() == 0
  end

  test "restarts crashed agent" do
    {:ok, pid} = AgentDynamicSupervisor.start_agent(%{type: :scanner})
    ref = Process.monitor(pid)

    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}

    # DynamicSupervisor restarts the child
    Process.sleep(50)
    assert AgentDynamicSupervisor.count_agents() == 1
  end
end
```

## Best Practices

**Set Appropriate max_children Limits**: Configure `max_children` based on available system resources. Unbounded process creation can exhaust memory and CPU, leading to cascading failures across the supervision tree.

**Use Transient Restart for Task Workers**: Workers that perform a discrete task and exit normally should use `restart: :transient` to avoid unnecessary restarts. Only permanently running services should use `restart: :permanent`.

**Pair with Registry for Named Lookup**: Always pair DynamicSupervisors with an OTP Registry for named process discovery. Without a registry, finding specific child processes requires iterating `which_children/1`, which is O(n) and should not be used in hot paths.

**Monitor Restart Intensity**: Tune `max_restarts` and `max_seconds` to match the expected failure profile. Too aggressive limits (low max_restarts) cause the supervisor to crash on transient failures; too permissive limits mask systemic issues.

## Use Cases

- **Agent Lifecycle Management**: Spawning AIAD agent worker processes on demand for task execution, with automatic cleanup on task completion and fault recovery on agent crash
- **Session Management**: Managing user sessions and LiveView connections as dynamically supervised processes that scale with active user count
- **Investigation Workflows**: Running parallel OSINT data source queries as independent child processes under a DynamicSupervisor for concurrent intelligence gathering
- **Batch Processing**: Spawning temporary worker processes for parallel quality gate checks, security scans, and compliance assessments
- **Connection Pools**: Managing pools of WebSocket, HTTP, or database connections that grow and shrink based on demand

## Related Concepts

- [Supervisor](@/glossary/supervisor.md) - Static supervisor for fixed child sets; parent concept
- [Fault Tolerance](@/glossary/fault-tolerance.md) - System property enabled by supervised process restart
- [Agent](@/glossary/agent.md) - AIAD agents spawned under DynamicSupervisors
- [Process Isolation](@/glossary/process-isolation.md) - BEAM isolation enabling safe independent restart
- [Registry (OTP)](@/glossary/registry-otp.md) - Named process lookup complementing dynamic spawning
- [Let It Crash](@/glossary/let-it-crash.md) - Philosophy enabled by supervisor-based recovery
- [Cluster](@/glossary/cluster.md) - Distributed DynamicSupervisors via Horde for cluster deployments
- [Broadway](@/glossary/broadway.md) - Data pipeline using DynamicSupervisors for worker management
- [Circuit Breaker](@/glossary/circuit-breaker.md) - Pattern protecting DynamicSupervisors from cascade failures
- [Load Balancing](@/glossary/load-balancing.md) - Distributing work across dynamically supervised processes

## See Also

- [Architecture](@/architecture/_index.md) - Platform supervision architecture
- [Technologies](@/technologies/_index.md) - OTP behaviors and patterns
- [Agents](@/agents/_index.md) - Agent lifecycle managed through DynamicSupervisors

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)