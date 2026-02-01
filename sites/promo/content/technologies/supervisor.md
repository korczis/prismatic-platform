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

The Supervisor behaviour is the fault-tolerance mechanism that ensures the Prismatic Platform's 404+ agents and services keep running even when individual components fail. Supervisors monitor child processes and automatically restart them according to configurable strategies when crashes occur, implementing the BEAM's "let it crash" philosophy.

The Prismatic Platform's supervision tree is hierarchical -- top-level supervisors manage application-level supervisors, which in turn manage domain-specific supervisors, which finally supervise individual GenServer processes. This tree structure isolates failures: a crash in one agent does not propagate to unrelated agents, and the supervision strategy determines whether siblings are restarted as well.

DynamicSupervisor extends this pattern for the platform's agent system, where agents are started and stopped dynamically based on operational needs, each supervised independently with automatic restart on failure.

## Key Features

- **Restart Strategies**: `:one_for_one`, `:one_for_all`, `:rest_for_one`
- **Max Restarts**: Configurable restart intensity to prevent restart loops
- **Child Specs**: Declarative child process configuration
- **DynamicSupervisor**: On-demand child process management
- **Shutdown Ordering**: Graceful shutdown in reverse start order
- **Automatic Recovery**: Self-healing without manual intervention

## Platform Integration

Supervision trees provide automatic fault recovery across the platform.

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
      {DynamicSupervisor, name: PrismaticAgents.AgentSupervisor, strategy: :one_for_one},
      PrismaticAgents.Coordinator,
      PrismaticAgents.HealthMonitor
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end
end
```

## Configuration

```elixir
# Supervision tree configuration options
Supervisor.init(children,
  strategy: :one_for_one,  # Only restart the failed child
  max_restarts: 3,          # Max 3 restarts...
  max_seconds: 5            # ...within 5 seconds
)
```

## Related Technologies

- [GenServer](@/technologies/genserver.md) - Supervised process implementation
- [Erlang/OTP](@/technologies/erlang-otp.md) - The supervision framework
- [BEAM VM](@/technologies/beam.md) - Process lifecycle management

## Related Apps

- All 90 Prismatic Platform applications use Supervisor trees
