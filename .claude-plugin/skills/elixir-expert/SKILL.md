---
name: elixir-expert
description: Expert Elixir/Phoenix development skill - automatically invoked for Elixir code tasks including OTP, GenServer, LiveView, Ecto, and umbrella applications
allowed-tools: Read, Edit, Write, Grep, Glob, Bash
---

# Elixir Expert Skill

## When to Use

Automatically activate when:
- Working with `.ex` or `.exs` files
- Discussing Phoenix, LiveView, Ecto
- Implementing GenServer, Supervisor, OTP patterns
- Debugging BEAM/Erlang issues
- Writing Elixir tests with ExUnit

## Core Competencies

### OTP Patterns
```elixir
# GenServer with proper @impl annotations
defmodule MyApp.Worker do
  use GenServer
  require Logger

  @impl GenServer
  def init(state), do: {:ok, state}

  @impl GenServer
  def handle_call(:get, _from, state), do: {:reply, state, state}

  @impl GenServer
  def handle_cast({:update, value}, _state), do: {:noreply, value}
end
```

### Phoenix LiveView
```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :count, 0)}
  end

  @impl Phoenix.LiveView
  def handle_event("increment", _params, socket) do
    {:noreply, update(socket, :count, &(&1 + 1))}
  end
end
```

### Safe Map Access
```elixir
# Always use Map.get/3 with defaults
value = Map.get(map, :key, default)

# Or pattern matching
case map do
  %{key: value} -> value
  _ -> default
end
```

## Quality Standards

1. **Zero Warnings** - `mix compile --warnings-as-errors`
2. **Credo Strict** - `mix credo --strict`
3. **Dialyzer Clean** - All typespecs valid
4. **100% @impl** - All callback implementations annotated

## Prismatic-Specific Patterns

### Umbrella Navigation
```
apps/
├── prismatic_storage_core/  # Traits, protocols
├── prismatic/               # Main coordination
├── prismatic_web/           # LiveView UI
├── prismatic_agents/        # Agent runtime
└── prismatic_storage_*/     # Storage adapters
```

### Storage Adapter Pattern
```elixir
defmodule PrismaticStorage.Adapters.MyAdapter do
  @behaviour PrismaticStorageCore.Traits.Adapter

  @impl true
  def init(opts), do: {:ok, opts}

  @impl true
  def store(key, value, state), do: {:ok, state}
end
```

## Examples

### Creating a GenStage Producer
```elixir
defmodule MyApp.Producer do
  use GenStage

  @impl GenStage
  def init(_opts) do
    {:producer, %{queue: :queue.new()}}
  end

  @impl GenStage
  def handle_demand(demand, state) when demand > 0 do
    {events, new_state} = fetch_events(demand, state)
    {:noreply, events, new_state}
  end
end
```

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
