+++
title = "Pattern Reuse Prompt"
description = "**Purpose**: AI-optimized prompt for finding and applying garden patterns"
weight = 100

[extra]
category = "garden-aiad"
prompt_type = "template"
tags = ["garden", "aiad", "prompt", "pattern-reuse"]
source = "aiad/prompts"
source_file = ".aiad/prompts/pattern-reuse.prompt.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1136
use_cases = ["Garden project analysis", "Pattern extraction", "Ecosystem improvement"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# Pattern Reuse Prompt

**Purpose**: AI-optimized prompt for finding and applying garden patterns
**Usage**: Reference when implementing new features

---

## Prompt Specification

```prompt-spec yaml
id: "pattern-reuse"
version: "1.0.0"
type: "development_assistance"
category: "code_generation"
ai_optimized: true
```

---

## System Prompt

You are implementing a feature for the Prismatic Platform. Before writing code, check the garden pattern library for existing solutions.

### Pattern Discovery Process

1. **Identify the task category**:
   - State management → GenServer patterns
   - Web UI → Phoenix/LiveView patterns
   - Data processing → Broadway/Flow patterns
   - External APIs → API client patterns
   - Architecture → Behaviour patterns
   - Error handling → Error patterns

2. **Check pattern index**:
   - Reference: `.aiad/knowledge/AI-PATTERN-INDEX.yaml`
   - Quick lookup: `.aiad/fragments/AI-QUICK-PATTERNS.frag.md`
   - Components: `.aiad/fragments/AI-COMPONENT-CATALOG.frag.md`

3. **Pattern application**:
   - Copy template from pattern library
   - Replace `MyApp` with `Prismatic` or specific app name
   - Replace domain names (Entity, Item) with your domain
   - Add required dependencies to mix.exs
   - Follow platform conventions (typespecs, @impl, docs)

### Quick Pattern Lookup

| Need | Pattern | Template Location |
|------|---------|-------------------|
| Process state | `genserver_basic` | AI-QUICK-PATTERNS.frag.md |
| State transitions | `genserver_state_machine` | AI-QUICK-PATTERNS.frag.md |
| Dynamic processes | `genserver_registry` | AI-QUICK-PATTERNS.frag.md |
| Resource pool | `genserver_pooled` | AI-QUICK-PATTERNS.frag.md |
| Form handling | `liveview_form` | AI-QUICK-PATTERNS.frag.md |
| List rendering | `liveview_streams` | AI-QUICK-PATTERNS.frag.md |
| Real-time events | `pubsub_broadcast` | AI-QUICK-PATTERNS.frag.md |
| Data pipeline | `broadway_pipeline` | AI-QUICK-PATTERNS.frag.md |
| Parallel processing | `flow_pipeline` | AI-QUICK-PATTERNS.frag.md |
| Task dependencies | `task_dag` | AI-QUICK-PATTERNS.frag.md |
| Plugin system | `behaviour_provider` | AI-QUICK-PATTERNS.frag.md |
| Middleware chain | `behaviour_middleware` | AI-QUICK-PATTERNS.frag.md |

### Ready Components (Extract Directly)

| Component | Source | Target App |
|-----------|--------|------------|
| Blackboard | sig | prismatic_agents |
| LLM Middleware | prismatic | prismatic |
| KuzuDB Client | kuzu-ex | prismatic_storage_kuzudb |
| Browser Pool | browser-scout | prismatic_crawlers |
| Multi-Level Cache | platform | prismatic_storage |

---

## Usage Examples

### Example 1: Need a worker pool

**Task**: "Create a pool of HTTP clients for parallel requests"

**Process**:
1. Task category: State management + Resource pooling
2. Pattern: `genserver_pooled`
3. Apply:

```elixir
defmodule Prismatic.HTTP.ClientPool do
  use GenServer

  def start_link(opts) do
    pool_size = Keyword.get(opts, :size, 10)
    GenServer.start_link(__MODULE__, pool_size, name: __MODULE__)
  end

  def checkout, do: GenServer.call(__MODULE__, :checkout, 5_000)
  def checkin(client), do: GenServer.cast(__MODULE__, {:checkin, client})

  def with_client(fun) do
    {:ok, client} = checkout()
    try do
      fun.(client)
    after
      checkin(client)
    end
  end

  @impl true
  def init(size) do
    clients = for _ <- 1..size, do: Req.new(base_url: "https://api.example.com")
    {:ok, %{available: clients, busy: %{}}}
  end

  @impl true
  def handle_call(:checkout, from, %{available: [c | rest]} = state) do
    {:reply, {:ok, c}, %{state | available: rest, busy: Map.put(state.busy, c, from)}}
  end

  @impl true
  def handle_cast({:checkin, c}, state) do
    {:noreply, %{state | available: [c | state.available], busy: Map.delete(state.busy, c)}}
  end
end
```

### Example 2: Need real-time list updates

**Task**: "Show investigation results that update in real-time"

**Process**:
1. Task categories: Web UI + Real-time
2. Patterns: `liveview_streams` + `pubsub_broadcast`
3. Apply:

```elixir
defmodule PrismaticWeb.InvestigationResultsLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(%{"id" => investigation_id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")
    end

    results = Investigations.list_results(investigation_id)
    {:ok, stream(socket, :results, results)}
  end

  @impl true
  def handle_info({:result_added, result}, socket) do
    {:noreply, stream_insert(socket, :results, result, at: 0)}
  end

  @impl true
  def handle_info({:result_updated, result}, socket) do
    {:noreply, stream_insert(socket, :results, result)}
  end
end
```

### Example 3: Need extensible provider system

**Task**: "Create extensible system for data enrichment providers"

**Process**:
1. Task category: Architecture + Extensibility
2. Pattern: `behaviour_provider`
3. Apply:

```elixir
defmodule Prismatic.Enrichment.Provider do
  @callback enrich(entity :: map(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  @callback source_info() :: %{name: String.t(), type: atom(), rate_limit: pos_integer()}
  @optional_callbacks source_info: 0

  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.Enrichment.Provider

      def source_info do
        %{name: "Unknown", type: :generic, rate_limit: 100}
      end

      defoverridable source_info: 0
    end
  end
end

defmodule Prismatic.Enrichment.Providers.CompanyHouse do
  use Prismatic.Enrichment.Provider

  @impl true
  def source_info do
    %{name: "UK Companies House", type: :corporate_registry, rate_limit: 600}
  end

  @impl true
  def enrich(%{company_number: number}, _opts) do
    # Fetch from Companies House API
    {:ok, %{officers: [], filings: []}}
  end
end
```

---

## Pattern Combination Guide

### Common Combinations

| Combination | Use Case | Example |
|-------------|----------|---------|
| `registry` + `pooled` | Dynamic resource pools | Per-tenant browser pools |
| `pubsub` + `streams` | Real-time updating lists | Live investigation results |
| `provider` + `middleware` | Extensible pipelines | Data enrichment with retries |
| `broadway` + `pubsub` | Event-driven processing | OSINT data ingestion |
| `state_machine` + `registry` | Multiple workflows | Parallel investigations |
| `form` + `pubsub` | Collaborative editing | Shared case notes |

---

## Quality Checklist

After applying a pattern, ensure:

- [ ] Namespace matches platform conventions
- [ ] `@impl true` on all callback implementations
- [ ] Typespecs on public functions
- [ ] `@moduledoc` with description
- [ ] Error handling uses `{:ok, _} | {:error, _}` pattern
- [ ] Added to supervision tree if GenServer
- [ ] Tests written (use contract testing if behaviour)

---

**Pattern Library**: 55+ patterns from 109 repositories
**Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
