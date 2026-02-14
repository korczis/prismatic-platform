+++
title = "GenServer"
weight = 73
[extra]
category = "protocol"
description = "Generic server OTP behaviour for implementing stateful processes with synchronous and asynchronous message handling"
url = "https://hexdocs.pm/elixir/GenServer.html"
version = "OTP"
icon = "genserver"
color = "purple"
+++

## Overview

GenServer is the [OTP](@/glossary/otp.md) [behaviour](@/glossary/behaviour.md) that implements the stateful process pattern underpinning virtually every component of the Prismatic Platform. Every agent, [registry](@/glossary/registry-otp.md), cache, coordinator, and service in the platform is a GenServer -- a process that maintains state, handles synchronous calls, asynchronous casts, and system messages in a standardized, fault-tolerant manner.

The Prismatic Platform has over 400 GenServer-based processes running concurrently, each supervised by an OTP [Supervisor](@/glossary/supervisor.md). GenServer's standardized callback interface (`init/1`, `handle_call/3`, `handle_cast/2`, `handle_info/2`) provides a consistent programming model that makes every stateful component in the platform structurally identical, simplifying debugging and maintenance.

GenServer's integration with OTP supervision means that when a process crashes (and the [BEAM](@/glossary/beam.md)'s "[let it crash](@/glossary/let-it-crash.md)" philosophy encourages accepting crashes), the Supervisor automatically restarts it with clean state, ensuring system-wide resilience.

## Key Features

- **State Management**: Encapsulated mutable state within a process
- **Synchronous Calls**: Request-response pattern with timeout support
- **Asynchronous Casts**: Fire-and-forget message handling
- **System Messages**: Handle monitoring, linking, and process lifecycle
- **Timeout Handling**: Idle timeout callbacks for cleanup
- **Hot Code Upgrade**: `code_change/3` for live system updates

## Platform Integration

GenServer is the foundation of every stateful platform component.

```elixir
defmodule PrismaticClaude.StackConversation do
  use GenServer

  @impl true
  def init(_opts) do
    table = :ets.new(:stack_frames, [:ordered_set, :protected])
    {:ok, %{table: table, frame_id: 0, checkpoints: %{}}}
  end

  @impl true
  def handle_call(:get_stack, _from, state) do
    frames = :ets.tab2list(state.table)
    {:reply, {:ok, frames}, state}
  end

  @impl true
  def handle_call({:push, frame_data}, _from, state) do
    new_id = state.frame_id + 1
    :ets.insert(state.table, {new_id, frame_data})
    {:reply, {:ok, new_id}, %{state | frame_id: new_id}}
  end
end
```

## Configuration

```elixir
# GenServer start options
GenServer.start_link(__MODULE__, initial_state,
  name: __MODULE__,
  timeout: 30_000,
  hibernate_after: 15_000,
  spawn_opt: [fullsweep_after: 20]
)
```

## Related Technologies

- [Supervisor](@/technologies/supervisor.md) - Process supervision
- [Erlang/OTP](@/technologies/erlang-otp.md) - The OTP framework
- [BEAM VM](@/technologies/beam.md) - Process execution environment
- [Phoenix PubSub](@/technologies/pubsub.md) - Inter-process messaging

## Related Apps

- All 90 Prismatic Platform applications use GenServer extensively
