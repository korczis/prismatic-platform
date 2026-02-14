+++
title = "Erlang/OTP"
weight = 2
[extra]
category = "language"
description = "Battle-tested runtime system for building fault-tolerant, distributed, and highly concurrent applications"
url = "https://www.erlang.org"
version = "27+"
icon = "erlang"
color = "red"
+++

## Overview

Erlang/[OTP](@/glossary/otp.md) (Open Telecom Platform) is the runtime foundation upon which the entire Prismatic Platform operates. Originally developed by Ericsson in 1986 for telecommunications systems, Erlang was designed from the ground up for concurrency, distribution, [fault tolerance](@/glossary/fault-tolerance.md), and hot code upgrades -- properties that are essential for the Prismatic Platform's 24/7 intelligence operations.

OTP provides a set of libraries, design principles, and behaviours ([GenServer](@/glossary/genserver.md), [Supervisor](@/glossary/supervisor.md), Application) that standardize how concurrent and distributed applications are structured. The Prismatic Platform uses OTP extensively -- every stateful component runs as a supervised process, every agent is a GenServer, and every subsystem is an OTP application.

The combination of Erlang's preemptive scheduler, lightweight processes, and OTP's supervision strategies enables the platform to run 404+ agents concurrently while maintaining 99.9%+ uptime and automatic recovery from failures.

## Key Features

- **Lightweight Processes**: Millions of isolated processes with ~2KB memory footprint each
- **Preemptive Scheduling**: Fair CPU time allocation across all processes with reduction counting
- **OTP Behaviours**: Standardized patterns (GenServer, Supervisor, [GenStage](@/glossary/genstage.md)) for common concurrency patterns
- **Hot Code Upgrades**: Update running systems without downtime
- **Distribution**: Built-in node clustering with transparent [message passing](@/glossary/message-passing.md)
- **[ETS](@/glossary/ets.md)/DETS**: High-performance in-memory and disk-based term storage
- **Observer**: Built-in runtime introspection and monitoring tools

## Platform Integration

OTP [supervision tree](@/glossary/supervision-tree.md)s form the backbone of every Prismatic application, ensuring fault tolerance and automatic recovery.

```elixir
# OTP Supervision tree for platform safety
defmodule PrismaticSafety.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticSafety.QualityFloorGuardian,
      PrismaticSafety.ArchitectureDebtDetector,
      {Registry, keys: :unique, name: PrismaticSafety.Registry},
      {DynamicSupervisor, name: PrismaticSafety.AgentSupervisor, strategy: :one_for_one}
    ]

    opts = [strategy: :one_for_one, name: PrismaticSafety.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
```

## Configuration

```elixir
# vm.args - BEAM VM configuration
+P 1000000    # Max processes
+Q 1000000    # Max ports
+S 8:8        # Schedulers
+stbt db      # Scheduler bind type
+sub true     # Scheduler utilization balancing
+Bi           # Break handler ignore
```

## Related Technologies

- [Elixir](@/technologies/elixir.md) - The language running on the [BEAM](@/glossary/beam.md)
- [BEAM VM](@/technologies/beam.md) - The virtual machine
- [GenServer](@/technologies/genserver.md) - OTP generic server [behaviour](@/glossary/behaviour.md)
- [Supervisor](@/technologies/supervisor.md) - OTP supervision trees
- [ETS](@/technologies/ets.md) - In-memory term storage

## Related Apps

- [prismatic_safety](@/apps/prismatic-safety.md) - Platform safety and quality systems
- [prismatic_agents](@/apps/prismatic-agents.md) - Agent runtime with OTP supervision
- [prismatic_claude](@/apps/prismatic-claude.md) - Claude integration with GenServer state management
