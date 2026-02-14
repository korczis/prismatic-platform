+++
title = "Supervisor"
weight = 74
[extra]
category = "protocol"
description = "OTP behaviour for building fault-tolerant supervision trees that automatically restart failed processes"
url = "https://hexdocs.pm/elixir/Supervisor.html"
version = "OTP"
icon = "supervisor"
color = "blue"
+++

## Overview

The Supervisor [behaviour](@/glossary/behaviour.md) is the fault-tolerance mechanism that ensures the Prismatic Platform's 404+ agents and services keep running even when individual components fail. Supervisors monitor child processes and automatically restart them according to configurable strategies when crashes occur, implementing the [BEAM VM](@/technologies/beam.md)'s "[let it crash](@/glossary/let-it-crash.md)" philosophy.

The Prismatic Platform's [supervision tree](@/glossary/supervision-tree.md) is hierarchical -- top-level supervisors manage application-level supervisors, which in turn manage domain-specific supervisors, which finally supervise individual [GenServer](@/technologies/genserver.md) processes. This tree structure isolates failures: a crash in one agent does not propagate to unrelated agents, and the supervision strategy determines whether siblings are restarted as well. The platform's `PrismaticSupervisor` application provides dependency-aware startup ordering and domain-based supervision grouping.

DynamicSupervisor extends this pattern for the platform's agent system, where agents are started and stopped dynamically based on operational needs. Each agent runs under its own supervision with automatic restart on failure, and the `PrismaticAgents.AgentSupervisor` tracks all active agents through an [ETS](@/technologies/ets.md)-backed [registry](@/glossary/registry-otp.md).

## Key Features

- **Restart Strategies**: `:one_for_one` (restart only the failed child), `:one_for_all` (restart all children), `:rest_for_one` (restart the failed child and those started after it)
- **Max Restarts**: Configurable restart intensity (`max_restarts` within `max_seconds`) to prevent infinite restart loops
- **Child Specs**: Declarative child process configuration with start functions, shutdown timeouts, and restart policies
- **DynamicSupervisor**: On-demand child process management for runtime-spawned agents and workers
- **Shutdown Ordering**: Graceful shutdown in reverse start order, ensuring dependent processes stop before their dependencies
- **Automatic Recovery**: [Self-healing](@/glossary/self-healing.md) without manual intervention -- the platform recovers from transient failures automatically

## Platform Integration

Supervision trees provide automatic fault recovery across the platform. The agent supervisor manages the entire agent lifecycle.

```elixir
defmodule PrismaticAgents.Supervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Registry, keys: :unique, name: PrismaticAgents.Registry},
      {DynamicSupervisor, name: PrismaticAgents.AgentSupervisor,
                          strategy: :one_for_one},
      PrismaticAgents.Coordinator,
      PrismaticAgents.HealthMonitor
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end
end
```

Individual agents are started dynamically and supervised independently. If an agent crashes, only that agent restarts -- the coordinator and other agents continue unaffected.

```elixir
defmodule PrismaticAgents.AgentManager do
  @doc "Start a new agent under the dynamic supervisor"
  def start_agent(agent_spec) do
    child_spec = {PrismaticAgents.Agent, agent_spec}

    case DynamicSupervisor.start_child(PrismaticAgents.AgentSupervisor, child_spec) do
      {:ok, pid} ->
        Registry.register(PrismaticAgents.Registry, agent_spec.id, pid)
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        {:ok, pid}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Gracefully stop an agent"
  def stop_agent(agent_id) do
    case Registry.lookup(PrismaticAgents.Registry, agent_id) do
      [{pid, _}] -> DynamicSupervisor.terminate_child(PrismaticAgents.AgentSupervisor, pid)
      [] -> {:error, :not_found}
    end
  end
end
```

The `PrismaticSupervisor` application adds dependency resolution on top of standard supervision, ensuring that storage adapters start before the applications that depend on them:

```elixir
defmodule PrismaticSupervisor.DependencyResolver do
  def resolve_start_order(apps) do
    graph = build_dependency_graph(apps)
    case topological_sort(graph) do
      {:ok, ordered} -> {:ok, ordered}
      {:error, :cycle} -> {:error, :circular_dependency}
    end
  end
end
```

## Configuration

```elixir
# Supervision tree configuration options
Supervisor.init(children,
  strategy: :one_for_one,   # Only restart the failed child
  max_restarts: 3,           # Max 3 restarts...
  max_seconds: 5             # ...within 5 seconds before supervisor itself crashes
)

# DynamicSupervisor for runtime-managed processes
DynamicSupervisor.init(
  strategy: :one_for_one,
  max_restarts: 100,
  max_seconds: 60,
  max_children: 500
)
```

## Best Practices

- **Design the supervision tree before writing code** -- the tree structure determines failure isolation boundaries
- **Use `:one_for_one` by default** -- most children are independent; `:one_for_all` should only be used when children share critical state
- **Set appropriate `max_restarts`** -- too low and transient failures crash the supervisor; too high and persistent failures cause restart storms
- **Use DynamicSupervisor for runtime-spawned processes** -- static Supervisor is for processes known at compile time
- **Never link processes across supervision boundaries** -- a linked process crash propagates outside the supervisor's control
- **Register supervised processes** -- use `Registry` or named processes so supervisors can find and manage their children

## Related Technologies

- [GenServer](@/technologies/genserver.md) - The primary supervised process implementation
- [Erlang/OTP](@/technologies/erlang-otp.md) - The supervision framework and OTP design principles
- [BEAM VM](@/technologies/beam.md) - Process lifecycle management and the "let it crash" philosophy
- [ETS](@/technologies/ets.md) - Registry storage for tracking supervised processes

## Related Apps

- All 90 Prismatic Platform applications use Supervisor trees
- [prismatic_supervisor](@/apps/prismatic-web.md) - Compositional supervision with dependency resolution
- [prismatic_agents](@/apps/prismatic-agents.md) - DynamicSupervisor-managed agent lifecycle
