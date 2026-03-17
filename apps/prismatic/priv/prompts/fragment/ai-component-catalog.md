+++
title = "AI Component Catalog - Ready for Extraction"
description = "**Purpose**: Production-ready components from garden for platform integration"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "ai-component-catalog"]
source = "aiad/fragments"
source_file = ".aiad/fragments/AI-COMPONENT-CATALOG.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 1324
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# AI Component Catalog - Ready for Extraction

**Purpose**: Production-ready components from garden for platform integration
**Usage**: Reference for AI when implementing features

---

## Tier 1: High Value - Ready Now

### Blackboard System (from sig)
**Purpose**: Multi-agent knowledge sharing
**Files**: 4 | **Complexity**: Medium | **Value**: Critical for agents

```elixir
# Target: apps/prismatic_agents/lib/prismatic_agents/blackboard.ex
defmodule Prismatic.Agents.Blackboard do
  use GenServer

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  def write(key, value, opts \\ []), do: GenServer.call(__MODULE__, {:write, key, value, opts})
  def read(key, opts \\ []), do: GenServer.call(__MODULE__, {:read, key, opts})
  def subscribe(pattern, callback), do: GenServer.call(__MODULE__, {:subscribe, pattern, callback})

  @impl true
  def init(_opts), do: {:ok, %{data: %{}, subscribers: []}}

  @impl true
  def handle_call({:write, key, value, _opts}, _from, state) do
    new_data = Map.put(state.data, key, %{value: value, timestamp: DateTime.utc_now()})
    notify_subscribers(state.subscribers, key, value)
    {:reply, :ok, %{state | data: new_data}}
  end

  @impl true
  def handle_call({:read, key, _opts}, _from, state) do
    case Map.get(state.data, key) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry.value}, state}
    end
  end

  defp notify_subscribers(subscribers, key, value) do
    Enum.each(subscribers, fn {pattern, callback} ->
      if String.match?(to_string(key), pattern), do: callback.(key, value)
    end)
  end
end
```

### LLM Middleware (from prismatic legacy)
**Purpose**: Request/response transformation for LLM calls
**Files**: 8 | **Complexity**: Low | **Value**: High for LLM integration

```elixir
# Target: apps/prismatic/lib/prismatic/llm/middleware.ex
defmodule Prismatic.LLM.Middleware do
  @callback call(request, next, opts) :: {:ok, response} | {:error, term()}

  def run(request, middlewares) do
    chain = Enum.reverse(middlewares)
    final = fn req -> execute_llm_call(req) end

    next = Enum.reduce(chain, final, fn {mw, opts}, next ->
      fn req -> mw.call(req, next, opts) end
    end)

    next.(request)
  end

  defp execute_llm_call(request), do: {:ok, request}
end

# Example middleware: Retry with backoff
defmodule Prismatic.LLM.Middleware.Retry do
  @behaviour Prismatic.LLM.Middleware

  @impl true
  def call(request, next, opts) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    retry_with_backoff(request, next, max_retries, 0)
  end

  defp retry_with_backoff(request, next, max, attempt) when attempt >= max do
    next.(request)
  end

  defp retry_with_backoff(request, next, max, attempt) do
    case next.(request) do
      {:ok, _} = result -> result
      {:error, :rate_limited} ->
        Process.sleep(trunc(:math.pow(2, attempt) * 1000))
        retry_with_backoff(request, next, max, attempt + 1)
      error -> error
    end
  end
end
```

### KuzuDB Client (from kuzu-ex)
**Purpose**: Graph database integration
**Files**: 29 | **Complexity**: Medium | **Value**: Critical for graph storage

```elixir
# Target: apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb/client.ex
defmodule PrismaticStorage.KuzuDB.Client do
  use GenServer

  def start_link(opts) do
    database_path = Keyword.fetch!(opts, :path)
    GenServer.start_link(__MODULE__, database_path, name: __MODULE__)
  end

  def query(cypher, params \\ %{}), do: GenServer.call(__MODULE__, {:query, cypher, params})
  def create_node(label, props), do: query("CREATE (n:#{label} $props) RETURN n", %{props: props})
  def create_edge(from, to, type, props \\ %{}) do
    query("""
    MATCH (a), (b) WHERE id(a) = $from AND id(b) = $to
    CREATE (a)-[r:#{type} $props]->(b) RETURN r
    """, %{from: from, to: to, props: props})
  end

  @impl true
  def init(path) do
    # Initialize KuzuDB connection
    {:ok, %{path: path, conn: nil}}
  end

  @impl true
  def handle_call({:query, cypher, params}, _from, state) do
    # Execute query
    {:reply, {:ok, []}, state}
  end
end
```

### Browser Pool (from browser-scout)
**Purpose**: Playwright browser instance management
**Files**: 4 | **Complexity**: Low | **Value**: High for scraping

```elixir
# Target: apps/prismatic_crawlers/lib/prismatic_crawlers/browser_pool.ex
defmodule Prismatic.Crawlers.BrowserPool do
  use GenServer

  defstruct [:browsers, :max_size, :available]

  def start_link(opts) do
    max_size = Keyword.get(opts, :max_size, 5)
    GenServer.start_link(__MODULE__, max_size, name: __MODULE__)
  end

  def checkout, do: GenServer.call(__MODULE__, :checkout, 30_000)
  def checkin(browser_id), do: GenServer.cast(__MODULE__, {:checkin, browser_id})

  def with_browser(fun) do
    {:ok, browser} = checkout()
    try do
      fun.(browser)
    after
      checkin(browser)
    end
  end

  @impl true
  def init(max_size) do
    browsers = for i <- 1..max_size, do: start_browser(i)
    {:ok, %__MODULE__{browsers: browsers, max_size: max_size, available: browsers}}
  end

  @impl true
  def handle_call(:checkout, _from, %{available: [b | rest]} = state) do
    {:reply, {:ok, b}, %{state | available: rest}}
  end

  def handle_call(:checkout, from, %{available: []} = state) do
    # Queue the request
    {:noreply, state}
  end

  @impl true
  def handle_cast({:checkin, browser}, state) do
    {:noreply, %{state | available: [browser | state.available]}}
  end

  defp start_browser(id), do: {:browser, id}
end
```

### Multi-Level Cache (from platform)
**Purpose**: L1/L2 caching with Nebulex
**Files**: 6 | **Complexity**: Low | **Value**: High for performance

```elixir
# Target: apps/prismatic_storage/lib/prismatic_storage/cache.ex
defmodule Prismatic.Storage.Cache do
  use Nebulex.Cache,
    otp_app: :prismatic_storage,
    adapter: Nebulex.Adapters.Multilevel

  defmodule L1 do
    use Nebulex.Cache,
      otp_app: :prismatic_storage,
      adapter: Nebulex.Adapters.Local
  end

  defmodule L2 do
    use Nebulex.Cache,
      otp_app: :prismatic_storage,
      adapter: Nebulex.Adapters.Partitioned
  end

  # Convenience functions
  def fetch(key, fun, opts \\ []) do
    case get(key) do
      nil ->
        value = fun.()
        put(key, value, opts)
        value
      value ->
        value
    end
  end

  def invalidate_pattern(pattern) do
    # Invalidate all keys matching pattern
    :ok
  end
end

# Config (config/config.exs):
# config :prismatic_storage, Prismatic.Storage.Cache,
#   model: :inclusive,
#   levels: [
#     {Prismatic.Storage.Cache.L1, gc_interval: :timer.hours(1)},
#     {Prismatic.Storage.Cache.L2, primary: Prismatic.Storage.Cache.L1}
#   ]
```

---

## Tier 2: Requires Adaptation

### OSINT Provider System (from sig)
**Purpose**: 250+ data source providers
**Complexity**: High (namespace migration)

```elixir
# Pattern for creating new OSINT provider
defmodule Prismatic.OSINT.Providers.Example do
  use Prismatic.OSINT.Provider

  @impl true
  def source_info do
    %{
      name: "Example Provider",
      country: "EU",
      type: :public_records,
      rate_limit: 100
    }
  end

  @impl true
  def fetch(query, opts) do
    # Implement API call
    {:ok, %{results: []}}
  end

  @impl true
  def normalize(raw_data) do
    # Transform to standard format
    {:ok, %{entities: [], relationships: []}}
  end
end
```

### LSP Server Components (from code-weaver)
**Purpose**: Language Server Protocol implementation
**Complexity**: High (GenLSP integration)

```elixir
# Pattern for LSP handler
defmodule Prismatic.LSP.Handler do
  use GenLSP.Handler

  @impl true
  def handle_request(%{"method" => "textDocument/completion"} = request, state) do
    completions = compute_completions(request)
    {:reply, %{items: completions}, state}
  end

  defp compute_completions(_request), do: []
end
```

---

## Extraction Checklist

When extracting a component:

1. [ ] Copy source files
2. [ ] Transform namespace (`Sig.` → `Prismatic.`)
3. [ ] Update module references
4. [ ] Migrate tests
5. [ ] Add to supervision tree
6. [ ] Update config if needed
7. [ ] Run `mix compile --warnings-as-errors`
8. [ ] Run tests
9. [ ] Update documentation

---

## Namespace Transformations

| Source | Target |
|--------|--------|
| `Sig.Blackboard` | `Prismatic.Agents.Blackboard` |
| `Sig.LLM.*` | `Prismatic.LLM.*` |
| `Sig.Providers.*` | `Prismatic.OSINT.Providers.*` |
| `KuzuEx.*` | `PrismaticStorage.KuzuDB.*` |
| `BrowserScout.*` | `Prismatic.Crawlers.*` |
| `Crisstal.*` | `Prismatic.Scrapers.*` |

---

**Source**: garden (109 repositories)
**Ready Components**: 14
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
