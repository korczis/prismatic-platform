+++
title = "GenServer"
weight = 37
[extra]
category = "elixir"
description = "OTP generic server behaviour for building stateful processes"
related_terms = ["otp", "supervision-tree", "ets", "behaviour", "registry-otp", "backpressure", "beam", "supervisor", "telemetry", "message-passing"]
keywords = ["GenServer OTP behaviour", "Elixir stateful processes", "client-server pattern OTP", "handle_call handle_cast", "GenServer callbacks explained", "OTP generic server", "process state management", "Elixir GenServer tutorial"]
tags = ["genserver", "otp", "elixir", "concurrency"]
+++

## Definition and Overview

GenServer (Generic Server) is an [OTP](@/glossary/otp.md) behaviour that abstracts the common client-server interaction pattern into a standardized, reusable module. It provides a uniform interface for synchronous requests (`handle_call/3`), asynchronous notifications (`handle_cast/2`), and system message handling (`handle_info/2`), while managing process state, crash recovery through supervision, and lifecycle callbacks. In the OTP philosophy, every piece of mutable state in an application should be owned by a dedicated GenServer process, ensuring that state access is serialized, failures are isolated, and recovery is automatic.

GenServer is the most fundamental building block in the OTP ecosystem. While the BEAM virtual machine provides the raw primitives of processes, message passing, and links/monitors, GenServer encodes decades of distributed systems experience into a standardized abstraction. It handles the boilerplate of process initialization, message loop management, timeout configuration, code change callbacks, and termination cleanup, allowing developers to focus on business logic expressed as pure callback implementations.

The behaviour pattern underlying GenServer is central to Elixir and Erlang's approach to software architecture. A behaviour defines a set of callback functions that a module must implement, similar to interfaces in object-oriented languages but with the addition of a default implementation (the GenServer module itself) that provides the process management infrastructure. This separation of concerns -- infrastructure in the behaviour, business logic in the callbacks -- is what enables OTP's legendary reliability in production systems.

## Technical Deep Dive

### Callback Interface

GenServer defines six callbacks, three of which are required and three optional:

| Callback | Required | Purpose | Return |
|----------|----------|---------|--------|
| `init/1` | Yes | Initialize process state | `{:ok, state}` or `{:stop, reason}` |
| `handle_call/3` | Yes | Synchronous request handling | `{:reply, reply, new_state}` |
| `handle_cast/2` | Yes | Asynchronous message handling | `{:noreply, new_state}` |
| `handle_info/2` | No | System/arbitrary message handling | `{:noreply, new_state}` |
| `terminate/2` | No | Cleanup before process exit | Ignored |
| `code_change/3` | No | Hot code upgrade support | `{:ok, new_state}` |

### Message Processing Model

GenServer processes messages sequentially from their mailbox:

```
Mailbox (FIFO Queue)          GenServer Process
┌───────────────────┐         ┌─────────────────────────────┐
│ {:call, from, msg} │────────>│ handle_call(msg, from, state)│
│ {:cast, msg}       │         │ handle_cast(msg, state)      │
│ {:info, msg}       │         │ handle_info(msg, state)      │
│ ...                │         │                              │
└───────────────────┘         │ State: current_state         │
                              └─────────────────────────────┘
```

Key properties of the message processing model:

- **Sequential processing**: Only one message is processed at a time, preventing race conditions on state
- **FIFO ordering**: Messages are processed in the order they arrive in the mailbox
- **Selective receive**: GenServer always processes the next message; it does not skip messages
- **Back-pressure**: If the process cannot keep up, the mailbox grows, providing a natural back-pressure signal

### Call vs. Cast vs. Info

Understanding the three message types is fundamental to GenServer usage:

```elixir
defmodule CounterServer do
  use GenServer

  # Client API

  # Synchronous: caller blocks until reply is received
  # Use for reads and operations where the caller needs the result
  def get_count(pid), do: GenServer.call(pid, :get_count)

  # Asynchronous: caller continues immediately, fire-and-forget
  # Use for writes where the caller doesn't need confirmation
  def increment(pid), do: GenServer.cast(pid, :increment)

  # Server Callbacks

  @impl GenServer
  def init(initial_count) do
    # Schedule periodic operations via handle_info
    Process.send_after(self(), :log_count, 60_000)
    {:ok, %{count: initial_count}}
  end

  @impl GenServer
  def handle_call(:get_count, _from, state) do
    {:reply, state.count, state}
  end

  @impl GenServer
  def handle_cast(:increment, state) do
    {:noreply, %{state | count: state.count + 1}}
  end

  @impl GenServer
  def handle_info(:log_count, state) do
    :telemetry.execute([:counter, :log], %{count: state.count}, %{})
    Process.send_after(self(), :log_count, 60_000)
    {:noreply, state}
  end
end
```

### Process Lifecycle

```
start_link/1  ──>  init/1  ──>  Message Loop  ──>  terminate/2  ──>  Process Exit
                     |              |    ^               ^
                     |              |    |               |
                     |              v    |               |
                     |         handle_* callbacks        |
                     |                                   |
                     └── {:stop, reason} ────────────────┘
```

The lifecycle integrates with supervision trees: when a supervised GenServer crashes, the supervisor detects the process exit, logs the failure, and starts a new instance according to the configured restart strategy. The new instance calls `init/1` with the original arguments, establishing fresh state.

### Timeout and Hibernation

GenServer supports timeouts and hibernation for resource management:

```elixir
@impl GenServer
def init(args) do
  # Timeout: if no message arrives in 30s, handle_info(:timeout, state) is called
  {:ok, initial_state, 30_000}
end

@impl GenServer
def handle_call(:expensive_query, _from, state) do
  result = compute_result(state)
  # Hibernate: reduce memory usage when idle
  {:reply, result, state, :hibernate}
end
```

Hibernation triggers a full garbage collection and reduces the process heap to the minimum, useful for processes that are mostly idle but hold large state between active periods.

## Architecture and Implementation

### Supervised GenServer Pattern

The standard production pattern places GenServers under supervision:

```elixir
defmodule PrismaticAgent.Supervisor do
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      {PrismaticAgent.Registry, []},
      {PrismaticAgent.Coordinator, []},
      {PrismaticAgent.HealthMonitor, interval: 30_000}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
```

### GenServer with ETS Backing

A common pattern combines GenServer state management with [ETS](@/glossary/ets-table.md) for concurrent reads:

```elixir
defmodule PrismaticCache.Store do
  @moduledoc """
  GenServer-managed cache with ETS-backed concurrent reads.
  Writes serialized through GenServer; reads bypass directly to ETS.
  """
  use GenServer

  @table :cache_store

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # Direct ETS read -- no GenServer message passing
  @spec get(term()) :: {:ok, term()} | {:error, :not_found}
  def get(key) do
    case :ets.lookup(@table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  # Serialized write through GenServer
  @spec put(term(), term()) :: :ok
  def put(key, value) do
    GenServer.call(__MODULE__, {:put, key, value})
  end

  @impl GenServer
  def init(_opts) do
    table = :ets.new(@table, [:set, :protected, :named_table, read_concurrency: true])
    {:ok, %{table: table, write_count: 0}}
  end

  @impl GenServer
  def handle_call({:put, key, value}, _from, state) do
    :ets.insert(@table, {key, value})
    {:reply, :ok, %{state | write_count: state.write_count + 1}}
  end
end
```

## Usage in Prismatic Platform

GenServer is the fundamental building block for stateful components across all 89 umbrella applications in the Prismatic Platform. The platform's OTP-first mandate means every piece of mutable state has its own GenServer process.

### Key GenServers

| Module | Lines | Purpose |
|--------|-------|---------|
| `StackConversation` | 1,128 | Stack-based conversation state with ETS persistence |
| `SessionLifecycle` | 905 | Session hooks with circuit breaker pattern |
| `QualityFloorGuardian` | ~500 | Autonomous quality monitoring and alerting |
| `AppRegistry` | ~400 | 89-app registry with dependency tracking |
| `HealthMonitor` | ~350 | Process and application health monitoring |
| `DomainSupervisor` | ~300 | Domain-grouped supervision management |

### Circuit Breaker Pattern

The SessionLifecycle GenServer implements a circuit breaker pattern to prevent cascading failures:

```elixir
defmodule PrismaticClaude.SessionLifecycle do
  @moduledoc """
  Session lifecycle management with circuit breaker protection.
  Auto-opens after 3 failures, auto-resets after 60 seconds.
  """
  use GenServer

  @failure_threshold 3
  @reset_timeout :timer.seconds(60)

  defstruct [
    :circuit_state,  # :closed | :open | :half_open
    :failure_count,
    :last_failure,
    :hooks
  ]

  @impl GenServer
  def init(_opts) do
    {:ok, %__MODULE__{
      circuit_state: :closed,
      failure_count: 0,
      last_failure: nil,
      hooks: load_hooks()
    }}
  end

  @impl GenServer
  def handle_call({:execute_hook, hook_name}, _from, %{circuit_state: :open} = state) do
    if time_to_reset?(state) do
      # Try half-open
      execute_with_circuit_breaker(hook_name, %{state | circuit_state: :half_open})
    else
      {:reply, {:error, :circuit_open}, state}
    end
  end

  def handle_call({:execute_hook, hook_name}, _from, state) do
    execute_with_circuit_breaker(hook_name, state)
  end

  defp execute_with_circuit_breaker(hook_name, state) do
    case execute_hook(hook_name, state.hooks) do
      {:ok, result} ->
        {:reply, {:ok, result}, %{state | circuit_state: :closed, failure_count: 0}}

      {:error, reason} ->
        new_count = state.failure_count + 1
        new_circuit = if new_count >= @failure_threshold, do: :open, else: state.circuit_state
        {:reply, {:error, reason}, %{state |
          failure_count: new_count,
          circuit_state: new_circuit,
          last_failure: DateTime.utc_now()
        }}
    end
  end

  defp time_to_reset?(%{last_failure: last}) do
    DateTime.diff(DateTime.utc_now(), last, :millisecond) >= @reset_timeout
  end
end
```

### Telemetry Integration

Platform GenServers emit telemetry events for observability:

```elixir
defmodule PrismaticTelemetry.GenServerInstrumentation do
  @moduledoc """
  Telemetry instrumentation for GenServer call/cast latency tracking.
  """

  @spec instrument_call(module(), atom(), fun()) :: term()
  def instrument_call(module, operation, fun) do
    start_time = System.monotonic_time()

    result = fun.()

    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :genserver, :call],
      %{duration: duration},
      %{module: module, operation: operation}
    )

    result
  end
end
```

## Best Practices

**Name GenServers for discoverability.** Use `name: __MODULE__` for singleton GenServers. For multiple instances, use `Registry`-based naming with `{:via, Registry, {MyRegistry, id}}`. Named processes can be found and monitored without tracking PIDs.

**Separate client API from server callbacks.** Define a clean public API at the top of the module (the client functions that send messages) and implement callbacks below. This separation makes the module's interface clear to consumers who should not care about process internals.

**Keep callback implementations fast.** GenServer processes messages sequentially. A slow `handle_call` blocks all subsequent messages. For expensive operations, offload work to a Task and reply asynchronously, or use `handle_continue/2` to defer work after the reply.

**Use `handle_continue/2` for post-initialization work.** Heavy initialization (loading data from disk, building caches) should happen in `handle_continue`, not `init/1`. This allows the supervisor to finish startup without blocking on slow initialization.

**Emit telemetry events.** Instrument GenServer operations with telemetry for production observability. Track message processing latency, mailbox size, and state size to detect performance issues early.

## Common Pitfalls

**Bottlenecking reads through GenServer.** Using `handle_call` for read operations serializes all readers through the process mailbox. For read-heavy workloads, store data in ETS and read directly, bypassing GenServer for reads while keeping writes serialized.

**Unbounded mailbox growth.** If messages arrive faster than the GenServer can process them, the mailbox grows without bound, eventually consuming all memory. Implement back-pressure through caller-side rate limiting or use GenStage/Broadway for demand-driven processing.

**Large state in GenServer heap.** Storing large datasets (millions of records) in GenServer state causes garbage collection pauses. Move large data to ETS, which has its own memory space and is not subject to per-process GC.

**Synchronous calls in init/1.** Making GenServer.call to other processes during init creates startup ordering dependencies and potential deadlocks. Use `handle_continue` for operations that depend on other processes being available.

**Missing @impl annotations.** Without `@impl GenServer`, typos in callback names silently create new functions rather than overriding callbacks. Always annotate callbacks with `@impl` for compile-time verification via [Dialyzer](@/glossary/dialyzer.md).

## Related Concepts

- [OTP](@/glossary/otp.md) -- Framework providing GenServer and other standard behaviours
- [Supervision Tree](@/glossary/supervision-tree.md) -- Process monitoring ensuring GenServer fault tolerance
- [ETS Table](@/glossary/ets-table.md) -- In-memory storage often backing GenServer state
- [Behaviour](@/glossary/behaviour.md) -- The callback mechanism that GenServer implements
- [GenStatem](@/glossary/gen-statem.md) -- State machine behaviour for processes with explicit states
- [Telemetry](@/glossary/telemetry.md) -- Metrics and events emitted by GenServer processes
- [Message Passing](@/glossary/message-passing.md) -- Communication model underlying GenServer interactions

## See Also

- [prismatic_agents](../../../apps/prismatic_agents/README.md) -- Each agent runs as a supervised GenServer
- [prismatic_claude](../../../apps/prismatic_claude/README.md) -- StackConversation and SessionLifecycle GenServers
- [prismatic_supervisor](../../../apps/prismatic_supervisor/README.md) -- Compositional supervision of GenServer processes
- [prismatic_storage_ets](../../../apps/prismatic_storage_ets/README.md) -- ETS adapter backed by GenServer state
- [prismatic_ollama](../../../apps/prismatic_ollama/README.md) -- Ollama coordinator GenServer
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Umbrella applications built on GenServer processes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)