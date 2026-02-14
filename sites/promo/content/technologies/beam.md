+++
title = "BEAM VM"
weight = 3
[extra]
category = "language"
description = "The Bogdan/Bjorn's Erlang Abstract Machine - virtual machine powering Elixir and Erlang with lightweight process concurrency"
url = "https://www.erlang.org/blog/a-brief-beam-primer/"
version = "OTP 27"
icon = "beam"
color = "red"
+++

## Overview

The BEAM (Bogdan/Bjorn's Erlang Abstract Machine) is the virtual machine that executes both Erlang and [Elixir](@/glossary/elixir.md) code. It is the critical infrastructure layer that gives the Prismatic Platform its exceptional concurrency, [fault tolerance](@/glossary/fault-tolerance.md), and real-time capabilities. Unlike the JVM or V8, the BEAM was purpose-built for massive concurrency with soft real-time guarantees.

The BEAM implements a preemptive scheduler that allocates CPU time fairly across all processes using reduction counting. Each BEAM process is extremely lightweight (~2KB initial heap) and fully isolated -- a crashing process cannot corrupt another process's memory. This isolation model is fundamental to the Prismatic Platform's architecture where 404+ agents operate independently.

The BEAM's garbage collection operates per-process, meaning GC pauses affect only individual processes rather than the entire system. This property is critical for the platform's real-time intelligence processing pipelines where latency spikes are unacceptable.

## Key Features

- **Per-Process GC**: Garbage collection isolated to individual processes, no global stop-the-world pauses
- **Preemptive Scheduling**: Reduction-based fair scheduling across all processes
- **SMP Support**: Symmetric multi-processing with one scheduler per CPU core
- **[Process Isolation](@/glossary/process-isolation.md)**: Complete memory isolation between processes
- **Distribution [Protocol](@/glossary/protocol.md)**: Native clustering with transparent inter-node communication
- **JIT Compilation**: Just-in-time compilation for improved performance ([OTP](@/glossary/otp.md) 24+)
- **NIFs**: Native Implemented Functions for performance-critical operations

## Platform Integration

The BEAM's process model underpins every Prismatic agent and service.

```elixir
# BEAM process characteristics in Prismatic
defmodule PrismaticAgents.ProcessMetrics do
  @doc "Demonstrates BEAM process capabilities"
  def platform_metrics do
    %{
      total_processes: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      schedulers: :erlang.system_info(:schedulers_online),
      memory_total: :erlang.memory(:total),
      run_queue: :erlang.statistics(:run_queue)
    }
  end
end
```

## Configuration

```elixir
# Runtime BEAM tuning for Prismatic
config :prismatic, :beam_config,
  process_limit: 1_000_000,
  port_limit: 1_000_000,
  scheduler_count: System.schedulers_online(),
  async_threads: 16
```

## Related Technologies

- [Elixir](@/technologies/elixir.md) - Primary language on the BEAM
- [Erlang/OTP](@/technologies/erlang-otp.md) - Runtime system and behaviours
- [ETS](@/technologies/ets.md) - BEAM's built-in term storage
- [GenServer](@/technologies/genserver.md) - Process abstraction on the BEAM

## Related Apps

- All 90 Prismatic Platform applications run on the BEAM
