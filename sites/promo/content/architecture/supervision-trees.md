+++
title = "Supervision Trees"
weight = 5
[extra]
icon = "cpu"
color = "blue"
description = "Self-healing process hierarchies powered by OTP supervisors"
+++

## Overview

Prismatic Platform's fault tolerance is built on OTP supervision trees. Every process has a supervisor that monitors and restarts it on failure, creating self-healing systems that recover automatically.

## Supervision Philosophy

> "Let it crash" - The Erlang/OTP philosophy

Instead of defensive programming with error handling everywhere, we:

1. Let processes crash on unexpected errors
2. Supervisors automatically restart them
3. State is recovered from events or storage
4. The system continues without intervention

## Architecture

```
Application
    │
    ├── MainSupervisor (one_for_one)
    │       │
    │       ├── AgentSupervisor (one_for_one)
    │       │       ├── Agent1
    │       │       ├── Agent2
    │       │       └── Agent3
    │       │
    │       ├── StorageSupervisor (rest_for_one)
    │       │       ├── ConnectionPool
    │       │       ├── CacheManager
    │       │       └── QueryProcessor
    │       │
    │       └── WebSupervisor (one_for_one)
    │               ├── Endpoint
    │               └── PubSub
```

## Restart Strategies

| Strategy | Behavior |
|----------|----------|
| `one_for_one` | Only restart the crashed child |
| `one_for_all` | Restart all children on any crash |
| `rest_for_one` | Restart crashed child and all after it |
| `simple_one_for_one` | Dynamic children, same spec |

### Example: Agent Supervisor

```elixir
defmodule PrismaticAgents.Supervisor do
  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      {PrismaticAgents.Registry, []},
      {PrismaticAgents.TaskSupervisor, []},
      {PrismaticAgents.Coordinator, []}
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
```

## Dynamic Supervision

Agents spawn dynamically with `DynamicSupervisor`:

```elixir
defmodule PrismaticAgents.DynamicSupervisor do
  use DynamicSupervisor

  def start_agent(agent_spec) do
    DynamicSupervisor.start_child(__MODULE__, {
      PrismaticAgents.Worker,
      agent_spec
    })
  end

  def terminate_agent(pid) do
    DynamicSupervisor.terminate_child(__MODULE__, pid)
  end
end
```

## Process Registry

Named process discovery:

```elixir
# Registration
Registry.register(PrismaticAgents.Registry, {:agent, agent_id}, %{
  type: :archer,
  started_at: DateTime.utc_now()
})

# Lookup
case Registry.lookup(PrismaticAgents.Registry, {:agent, agent_id}) do
  [{pid, metadata}] -> {:ok, pid, metadata}
  [] -> {:error, :not_found}
end
```

## Failure Recovery

### Graceful Degradation

```elixir
def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
  Logger.warning("Agent #{pid} crashed: #{inspect(reason)}")

  # Update internal state
  new_state = remove_agent(state, pid)

  # Supervisor will restart the agent automatically
  {:noreply, new_state}
end
```

### Circuit Breaker Pattern

```elixir
defmodule PrismaticAgents.CircuitBreaker do
  def call(agent_id, fun) do
    case get_circuit_state(agent_id) do
      :closed ->
        try_call(agent_id, fun)
      :open ->
        {:error, :circuit_open}
      :half_open ->
        try_call_with_probe(agent_id, fun)
    end
  end
end
```

## Monitoring

### Telemetry Events

```elixir
:telemetry.attach_many(
  "supervisor-metrics",
  [
    [:supervisor, :start_child, :stop],
    [:supervisor, :restart_child, :stop],
    [:supervisor, :terminate_child, :stop]
  ],
  &handle_supervisor_event/4,
  nil
)
```

### Health Checks

| Check | Interval | Threshold |
|-------|----------|-----------|
| Process count | 10s | Max 10,000 |
| Restart rate | 1min | Max 5/min |
| Memory per process | 30s | Max 100MB |
| Message queue | 5s | Max 1000 |

## Benefits

| Feature | Benefit |
|---------|---------|
| Automatic recovery | No manual intervention |
| Isolation | One crash doesn't cascade |
| Hot upgrades | Replace code without downtime |
| Observable | Full visibility into process tree |
