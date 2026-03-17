+++
title = "AI Quick Pattern Reference"
description = "**Purpose**: Compact pattern lookup for AI assistants"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "ai-quick-patterns"]
source = "aiad/fragments"
source_file = ".aiad/fragments/AI-QUICK-PATTERNS.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 813
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# AI Quick Pattern Reference

**Purpose**: Compact pattern lookup for AI assistants
**Usage**: Scan this file to find patterns by task

---

## Task → Pattern Quick Lookup

| If you need to... | Use this pattern | Complexity |
|-------------------|------------------|------------|
| Store process state | `genserver_basic` | Low |
| State machine with transitions | `genserver_state_machine` | Medium |
| Dynamic named processes | `genserver_registry` | Medium |
| Pool of workers/connections | `genserver_pooled` | Medium |
| Form with validation | `liveview_form` | Low |
| Efficient list rendering | `liveview_streams` | Medium |
| Real-time updates | `pubsub_broadcast` | Low |
| High-volume data processing | `broadway_pipeline` | Medium |
| Parallel data transformation | `flow_pipeline` | Medium |
| Task dependencies/workflow | `task_dag` | Medium |
| Extensible provider system | `behaviour_provider` | Medium |
| Request/response middleware | `behaviour_middleware` | Low |
| Sequential error handling | `error_with_clause` | Low |

---

## Copy-Paste Ready Templates

### GenServer Basic
```elixir
defmodule MyApp.Worker do
  use GenServer
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  @impl true
  def init(opts), do: {:ok, %{opts: opts}}
  @impl true
  def handle_call(:get, _from, state), do: {:reply, state, state}
  @impl true
  def handle_cast({:set, data}, state), do: {:noreply, Map.merge(state, data)}
end
```

### Registry-Based Dynamic Workers
```elixir
defmodule MyApp.DynamicWorker do
  use GenServer
  def start_link(id), do: GenServer.start_link(__MODULE__, id, name: via(id))
  def call(id, msg), do: GenServer.call(via(id), msg)
  defp via(id), do: {:via, Registry, {MyApp.Registry, id}}
  @impl true
  def init(id), do: {:ok, %{id: id}}
end
```

### LiveView Form
```elixir
defmodule MyAppWeb.FormLive do
  use MyAppWeb, :live_view
  def mount(_, _, socket), do: {:ok, assign(socket, changeset: Entity.changeset(%Entity{}, %{}))}
  def handle_event("validate", %{"entity" => p}, socket) do
    {:noreply, assign(socket, changeset: Entity.changeset(%Entity{}, p) |> Map.put(:action, :validate))}
  end
  def handle_event("save", %{"entity" => p}, socket) do
    case Entities.create(p) do
      {:ok, e} -> {:noreply, push_navigate(socket, to: ~p"/entities/#{e}")}
      {:error, cs} -> {:noreply, assign(socket, changeset: cs)}
    end
  end
end
```

### LiveView Streams
```elixir
defmodule MyAppWeb.ListLive do
  use MyAppWeb, :live_view
  def mount(_, _, socket), do: {:ok, stream(socket, :items, Items.list_all())}
  def handle_event("delete", %{"id" => id}, socket) do
    item = Items.get!(id)
    Items.delete(item)
    {:noreply, stream_delete(socket, :items, item)}
  end
end
```

### PubSub Events
```elixir
defmodule MyApp.Events do
  @pubsub MyApp.PubSub
  def subscribe(topic), do: Phoenix.PubSub.subscribe(@pubsub, topic)
  def broadcast(topic, event), do: Phoenix.PubSub.broadcast(@pubsub, topic, event)
end
```

### Broadway Pipeline
```elixir
defmodule MyApp.Pipeline do
  use Broadway
  def start_link(_) do
    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [module: {Broadway.DummyProducer, []}],
      processors: [default: [concurrency: 10]],
      batchers: [default: [batch_size: 100]]
    )
  end
  @impl true
  def handle_message(:default, msg, _), do: msg
  @impl true
  def handle_batch(:default, msgs, _, _), do: msgs
end
```

### Provider Behaviour
```elixir
defmodule MyApp.Provider do
  @callback fetch(map()) :: {:ok, map()} | {:error, term()}
  @callback normalize(map()) :: {:ok, map()} | {:error, term()}
  defmacro __using__(_) do
    quote do
      @behaviour MyApp.Provider
    end
  end
end
```

### With Clause Error Chain
```elixir
def process(params) do
  with {:ok, a} <- step_a(params),
       {:ok, b} <- step_b(a),
       {:ok, c} <- step_c(b) do
    {:ok, c}
  else
    {:error, reason} -> {:error, reason}
  end
end
```

---

## Pattern Combinations

| Combination | Use Case |
|-------------|----------|
| `registry + pooled` | Dynamic resource pools |
| `pubsub + streams` | Real-time updating lists |
| `provider + middleware` | Extensible processing pipeline |
| `broadway + pubsub` | Event-driven data processing |
| `state_machine + registry` | Multiple workflow instances |

---

## Dependencies to Add

```elixir
# mix.exs deps
{:broadway, "~> 1.0"},      # broadway_pipeline
{:flow, "~> 1.0"},          # flow_pipeline
{:nebulex, "~> 2.0"},       # caching patterns
{:rustler, "~> 0.30"},      # rust NIFs
```

---

**Source**: garden (109 repositories)
**Patterns**: 55+ validated
**Updated**: 2025-12-15

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
