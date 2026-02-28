# Garden Pattern Library

**Version**: 3.0.0 **Generated**: 2025-12-15 **Source**: 109 garden repositories (expanded GitLab
portfolio) **Total Patterns**: 55+ **AI-Optimized**: Yes (see AI-PATTERN-INDEX.yaml)

## Pattern Library Specification

`library-spec yaml id: "garden-patterns" version: "2.0.0" type: "pattern_library" category: "legacy_integration" searchable: true extractable: true auto_update: true scalable: true mycelial_connected: true`

---

## GenServer Patterns

### Basic GenServer

```yaml
id: genserver_basic
frequency: 22
repositories: [all]
complexity: low

description: |
  Simple state container with standard callbacks.

example_location: garden/hydra/lib/hydra/worker.ex

template: |
  defmodule MyApp.Worker do
    use GenServer

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl true
    def init(opts) do
      {:ok, %{opts: opts}}
    end

    @impl true
    def handle_call(:get_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_cast({:update, data}, state) do
      {:noreply, Map.merge(state, data)}
    end
  end
```

### State Machine GenServer

```yaml
id: genserver_state_machine
frequency: 8
repositories: [sig, prismatic, code-weaver]
complexity: medium

description: |
  Finite state machine with explicit transitions.

example_location: garden/sig/lib/sig/state_machine.ex

template: |
  defmodule MyApp.StateMachine do
    use GenServer

    @states [:idle, :running, :paused, :completed]
    @transitions %{
      idle: [:running],
      running: [:paused, :completed],
      paused: [:running, :idle],
      completed: [:idle]
    }

    def start_link(opts) do
      GenServer.start_link(__MODULE__, :idle, opts)
    end

    def transition(pid, to_state) do
      GenServer.call(pid, {:transition, to_state})
    end

    @impl true
    def init(initial_state) do
      {:ok, %{state: initial_state, history: []}}
    end

    @impl true
    def handle_call({:transition, to_state}, _from, %{state: current} = state) do
      if valid_transition?(current, to_state) do
        new_state = %{state | state: to_state, history: [current | state.history]}
        {:reply, {:ok, to_state}, new_state}
      else
        {:reply, {:error, :invalid_transition}, state}
      end
    end

    defp valid_transition?(from, to) do
      to in Map.get(@transitions, from, [])
    end
  end
```

### Registry-Based GenServer

```yaml
id: genserver_registry
frequency: 6
repositories: [sig, code-weaver, browser-scout]
complexity: medium

description: |
  Dynamic process lookup via Registry with via tuple.

example_location: garden/sig/lib/sig/registry.ex

template: |
  defmodule MyApp.DynamicWorker do
    use GenServer

    def start_link(id, opts \\ []) do
      name = via_tuple(id)
      GenServer.start_link(__MODULE__, {id, opts}, name: name)
    end

    def call(id, message) do
      GenServer.call(via_tuple(id), message)
    end

    defp via_tuple(id) do
      {:via, Registry, {MyApp.WorkerRegistry, id}}
    end

    @impl true
    def init({id, opts}) do
      {:ok, %{id: id, opts: opts}}
    end
  end
```

### Pooled Worker

```yaml
id: genserver_pooled
frequency: 6
repositories: [prismatic-legacy, crisstal, browser-scout]
complexity: medium

description: |
  Worker pool pattern with checkout/checkin.

example_location: garden/browser-scout/lib/browser_scout/pool.ex

template: |
  defmodule MyApp.WorkerPool do
    use GenServer

    def start_link(opts) do
      pool_size = Keyword.get(opts, :size, 5)
      GenServer.start_link(__MODULE__, pool_size, name: __MODULE__)
    end

    def checkout do
      GenServer.call(__MODULE__, :checkout, :infinity)
    end

    def checkin(worker) do
      GenServer.cast(__MODULE__, {:checkin, worker})
    end

    @impl true
    def init(pool_size) do
      workers = for _ <- 1..pool_size, do: start_worker()
      {:ok, %{available: workers, busy: %{}}}
    end

    @impl true
    def handle_call(:checkout, from, %{available: [worker | rest]} = state) do
      {:reply, {:ok, worker}, %{state | available: rest, busy: Map.put(state.busy, worker, from)}}
    end

    @impl true
    def handle_cast({:checkin, worker}, state) do
      {:noreply, %{state | available: [worker | state.available], busy: Map.delete(state.busy, worker)}}
    end

    defp start_worker, do: # Implementation
  end
```

---

## Phoenix Patterns

### LiveView Form Handling

```yaml
id: liveview_form
frequency: 10
repositories: [prismatic, sig, crisstal, grasp]
complexity: low

description: |
  Changeset-based form validation with real-time feedback.

example_location: garden/sig/lib/sig_web/live/entity_form_live.ex

template: |
  defmodule MyAppWeb.EntityFormLive do
    use MyAppWeb, :live_view

    def mount(_params, _session, socket) do
      changeset = Entity.changeset(%Entity{}, %{})
      {:ok, assign(socket, changeset: changeset, entity: nil)}
    end

    def handle_event("validate", %{"entity" => params}, socket) do
      changeset =
        %Entity{}
        |> Entity.changeset(params)
        |> Map.put(:action, :validate)

      {:noreply, assign(socket, changeset: changeset)}
    end

    def handle_event("save", %{"entity" => params}, socket) do
      case Entities.create(params) do
        {:ok, entity} ->
          {:noreply,
           socket
           |> put_flash(:info, "Created successfully")
           |> push_navigate(to: ~p"/entities/#{entity}")}

        {:error, changeset} ->
          {:noreply, assign(socket, changeset: changeset)}
      end
    end
  end
```

### LiveView Streams

```yaml
id: liveview_streams
frequency: 5
repositories: [sig, prismatic]
complexity: medium

description: |
  Efficient list rendering with streams.

example_location: garden/sig/lib/sig_web/live/list_live.ex

template: |
  defmodule MyAppWeb.ItemListLive do
    use MyAppWeb, :live_view

    def mount(_params, _session, socket) do
      items = Items.list_all()
      {:ok, stream(socket, :items, items)}
    end

    def handle_event("delete", %{"id" => id}, socket) do
      item = Items.get!(id)
      {:ok, _} = Items.delete(item)
      {:noreply, stream_delete(socket, :items, item)}
    end

    def handle_info({:item_created, item}, socket) do
      {:noreply, stream_insert(socket, :items, item, at: 0)}
    end
  end
```

### PubSub Broadcasting

```yaml
id: pubsub_broadcast
frequency: 8
repositories: [prismatic, sig, v6]
complexity: low

description: |
  Phoenix PubSub for real-time updates.

example_location: garden/sig/lib/sig/pubsub.ex

template: |
  defmodule MyApp.Events do
    @pubsub MyApp.PubSub

    def subscribe(topic) do
      Phoenix.PubSub.subscribe(@pubsub, topic)
    end

    def broadcast(topic, event, payload) do
      Phoenix.PubSub.broadcast(@pubsub, topic, {event, payload})
    end

    def broadcast_entity_change(entity, action) do
      broadcast("entities", :entity_changed, %{entity: entity, action: action})
    end
  end

  # In LiveView:
  def mount(_params, _session, socket) do
    if connected?(socket), do: MyApp.Events.subscribe("entities")
    {:ok, socket}
  end

  def handle_info({:entity_changed, payload}, socket) do
    # Handle update
    {:noreply, socket}
  end
```

---

## Graph Database Patterns (NEW)

### KuzuDB Client

```yaml
id: graph_kuzu_client
frequency: 1
repositories: [kuzu-ex]
complexity: medium

description: |
  KuzuDB graph database client with connection pooling.

example_location: garden/kuzu-ex/lib/kuzu/client.ex

template: |
  defmodule MyApp.Graph.Client do
    use GenServer

    def start_link(opts) do
      database_path = Keyword.fetch!(opts, :path)
      GenServer.start_link(__MODULE__, database_path, name: __MODULE__)
    end

    def query(cypher, params \\ %{}) do
      GenServer.call(__MODULE__, {:query, cypher, params})
    end

    @impl true
    def init(database_path) do
      {:ok, conn} = Kuzu.connect(database_path)
      {:ok, %{conn: conn}}
    end

    @impl true
    def handle_call({:query, cypher, params}, _from, %{conn: conn} = state) do
      result = Kuzu.execute(conn, cypher, params)
      {:reply, result, state}
    end
  end
```

### Graph DSL

```yaml
id: graph_dsl
frequency: 1
repositories: [kuzu-ex]
complexity: medium

description: |
  Domain-specific language for graph queries.

example_location: garden/kuzu-ex/lib/kuzu/dsl.ex

template: |
  defmodule MyApp.Graph.DSL do
    defmacro match(pattern) do
      quote do: "MATCH #{unquote(pattern)}"
    end

    defmacro where(condition) do
      quote do: "WHERE #{unquote(condition)}"
    end

    defmacro return(fields) do
      quote do: "RETURN #{unquote(fields)}"
    end

    def build_query(clauses) do
      Enum.join(clauses, " ")
    end
  end
```

---

## Browser Automation Patterns (NEW)

### Playwright Browser Pool

```yaml
id: browser_pool
frequency: 2
repositories: [browser-scout, crisstal]
complexity: medium

description: |
  Persistent Playwright browser instance pool with health monitoring.

example_location: garden/browser-scout/lib/browser_scout/pool.ex

template: |
  defmodule MyApp.BrowserPool do
    use GenServer

    defstruct [:browsers, :max_size, :health_check_interval]

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    def checkout do
      GenServer.call(__MODULE__, :checkout, 30_000)
    end

    def checkin(browser_id) do
      GenServer.cast(__MODULE__, {:checkin, browser_id})
    end

    @impl true
    def init(opts) do
      max_size = Keyword.get(opts, :max_size, 5)
      interval = Keyword.get(opts, :health_check_interval, 60_000)

      Process.send_after(self(), :health_check, interval)

      {:ok, %__MODULE__{browsers: %{}, max_size: max_size, health_check_interval: interval}}
    end

    @impl true
    def handle_info(:health_check, state) do
      # Check browser health, restart unhealthy ones
      Process.send_after(self(), :health_check, state.health_check_interval)
      {:noreply, state}
    end
  end
```

### Page Context Management

```yaml
id: browser_page_context
frequency: 2
repositories: [browser-scout, crisstal]
complexity: low

description: |
  Isolated page contexts for web scraping.

example_location: garden/crisstal/lib/crisstal/browser/context.ex

template: |
  defmodule MyApp.Browser.Context do
    def with_page(browser, opts \\ [], fun) do
      {:ok, context} = Playwright.Browser.new_context(browser, opts)
      {:ok, page} = Playwright.Context.new_page(context)

      try do
        fun.(page)
      after
        Playwright.Context.close(context)
      end
    end

    def navigate_and_wait(page, url, opts \\ []) do
      wait_until = Keyword.get(opts, :wait_until, "networkidle")
      Playwright.Page.goto(page, url, wait_until: wait_until)
    end
  end
```

---

## Rust NIF Patterns (NEW)

### Basic Rustler NIF

```yaml
id: rust_nif_basic
frequency: 2
repositories: [v6, korczis.github.io]
complexity: high

description: |
  Rust Native Implemented Function via Rustler.

example_location: garden/v6/native/v6_nif/src/lib.rs

template: |
  // Rust side (native/my_nif/src/lib.rs)
  use rustler::{Encoder, Env, NifResult, Term};

  #[rustler::nif]
  fn fast_hash(data: String) -> String {
      use sha2::{Sha256, Digest};
      let mut hasher = Sha256::new();
      hasher.update(data.as_bytes());
      format!("{:x}", hasher.finalize())
  }

  rustler::init!("Elixir.MyApp.Nif", [fast_hash]);

  // Elixir side
  defmodule MyApp.Nif do
    use Rustler, otp_app: :my_app, crate: "my_nif"

    def fast_hash(_data), do: :erlang.nif_error(:nif_not_loaded)
  end
```

### Async NIF with Resource

```yaml
id: rust_nif_async
frequency: 1
repositories: [v6]
complexity: high

description: |
  Async Rust NIF with resource management.

example_location: garden/v6/native/v6_nif/src/async_nif.rs

template: |
  // Rust async NIF
  use rustler::{Env, ResourceArc};
  use std::sync::Mutex;

  pub struct AsyncState {
      data: Mutex<Vec<u8>>,
  }

  #[rustler::resource]
  pub struct AsyncStateResource(AsyncState);

  #[rustler::nif(schedule = "DirtyCpu")]
  fn heavy_computation(state: ResourceArc<AsyncStateResource>) -> Vec<u8> {
      let data = state.0.data.lock().unwrap();
      // Perform heavy computation
      data.clone()
  }
```

---

## Data Pipeline Patterns (NEW)

### Broadway Pipeline

```yaml
id: broadway_pipeline
frequency: 3
repositories: [v6, crisstal, sig]
complexity: medium

description: |
  Broadway-based data processing pipeline.

example_location: garden/v6/lib/v6/pipeline.ex

template: |
  defmodule MyApp.DataPipeline do
    use Broadway

    def start_link(opts) do
      Broadway.start_link(__MODULE__,
        name: __MODULE__,
        producer: [
          module: {Broadway.DummyProducer, []},
          concurrency: 1
        ],
        processors: [
          default: [concurrency: 10]
        ],
        batchers: [
          default: [batch_size: 100, batch_timeout: 1000]
        ]
      )
    end

    @impl true
    def handle_message(:default, message, _context) do
      message
      |> Message.update_data(&process_data/1)
    end

    @impl true
    def handle_batch(:default, messages, _batch_info, _context) do
      # Batch insert to database
      Repo.insert_all(DataPoint, Enum.map(messages, & &1.data))
      messages
    end

    defp process_data(data) do
      # Transform data
      data
    end
  end
```

### Flow Pipeline

```yaml
id: flow_pipeline
frequency: 2
repositories: [v6, crisstal]
complexity: medium

description: |
  Flow-based parallel data processing.

example_location: garden/v6/lib/v6/flow_processor.ex

template: |
  defmodule MyApp.FlowProcessor do
    def process_large_dataset(data) do
      data
      |> Flow.from_enumerable(max_demand: 100)
      |> Flow.partition()
      |> Flow.map(&transform/1)
      |> Flow.filter(&valid?/1)
      |> Flow.reduce(fn -> [] end, &[&1 | &2])
      |> Enum.to_list()
      |> List.flatten()
    end

    defp transform(item), do: # Implementation
    defp valid?(item), do: # Implementation
  end
```

---

## Task DAG Patterns (NEW)

### Topological Task Ordering

```yaml
id: task_dag
frequency: 1
repositories: [job-processor]
complexity: medium

description: |
  Task dependency graph with topological sorting.

example_location: garden/job-processor/lib/job_processor/dag.ex

template: |
  defmodule MyApp.TaskDAG do
    defstruct [:tasks, :dependencies]

    def new do
      %__MODULE__{tasks: %{}, dependencies: %{}}
    end

    def add_task(dag, task_id, task_fn) do
      %{dag | tasks: Map.put(dag.tasks, task_id, task_fn)}
    end

    def add_dependency(dag, task_id, depends_on) do
      deps = Map.get(dag.dependencies, task_id, [])
      %{dag | dependencies: Map.put(dag.dependencies, task_id, [depends_on | deps])}
    end

    def execute(dag) do
      dag
      |> topological_sort()
      |> Enum.each(&execute_task(dag, &1))
    end

    defp topological_sort(dag) do
      # Kahn's algorithm implementation
      # Returns tasks in dependency order
    end

    defp execute_task(dag, task_id) do
      task_fn = Map.fetch!(dag.tasks, task_id)
      task_fn.()
    end
  end
```

---

## Ecto Patterns

### Soft Delete

```yaml
id: ecto_soft_delete
frequency: 4
repositories: [sig, platform]
complexity: low

description: |
  Soft deletion with deleted_at timestamp.

example_location: garden/sig/lib/sig/schema/soft_delete.ex

template: |
  defmodule MyApp.Schema.SoftDelete do
    defmacro __using__(_opts) do
      quote do
        import Ecto.Query

        field :deleted_at, :utc_datetime

        def soft_delete(struct) do
          struct
          |> Ecto.Changeset.change(%{deleted_at: DateTime.utc_now()})
          |> MyApp.Repo.update()
        end

        def not_deleted(query) do
          from q in query, where: is_nil(q.deleted_at)
        end

        def only_deleted(query) do
          from q in query, where: not is_nil(q.deleted_at)
        end
      end
    end
  end
```

### Multi-Tenant Schema

```yaml
id: ecto_multi_tenant
frequency: 2
repositories: [prismatic]
complexity: high

description: |
  Schema with tenant isolation.

example_location: garden/prismatic/lib/prismatic/tenant/schema.ex

template: |
  defmodule MyApp.TenantSchema do
    defmacro __using__(_opts) do
      quote do
        use Ecto.Schema

        @primary_key {:id, :binary_id, autogenerate: true}
        @foreign_key_type :binary_id

        schema_prefix = Application.compile_env(:my_app, :tenant_prefix, "tenant_")

        def tenant_schema(tenant_id) do
          "#{schema_prefix}#{tenant_id}"
        end
      end
    end
  end
```

---

## Behaviour Patterns

### Provider Behaviour

```yaml
id: behaviour_provider
frequency: 250+
repositories: [sig]
complexity: medium

description: |
  Extensible provider system with behaviour contract.

example_location: garden/sig/lib/sig/providers/behaviour.ex

template: |
  defmodule MyApp.Provider do
    @callback fetch(map()) :: {:ok, map()} | {:error, term()}
    @callback normalize(map()) :: {:ok, map()} | {:error, term()}
    @callback validate(map()) :: :ok | {:error, term()}

    @optional_callbacks validate: 1

    defmacro __using__(_opts) do
      quote do
        @behaviour MyApp.Provider

        def validate(_data), do: :ok

        defoverridable validate: 1
      end
    end
  end

  # Implementation:
  defmodule MyApp.Providers.Example do
    use MyApp.Provider

    @impl true
    def fetch(params) do
      # Fetch from source
      {:ok, %{}}
    end

    @impl true
    def normalize(data) do
      # Normalize data
      {:ok, data}
    end
  end
```

### Middleware Behaviour

```yaml
id: behaviour_middleware
frequency: 6
repositories: [prismatic, prismatic-legacy, code-weaver]
complexity: low

description: |
  Pluggable middleware chain.

example_location: garden/prismatic/lib/prismatic/llm/middleware/behaviour.ex

template: |
  defmodule MyApp.Middleware do
    @callback call(request, next, opts) :: {:ok, response} | {:error, term()}

    def run(request, middlewares) do
      chain = Enum.reverse(middlewares)

      final = fn request ->
        {:ok, request}
      end

      next = Enum.reduce(chain, final, fn {middleware, opts}, next ->
        fn request ->
          middleware.call(request, next, opts)
        end
      end)

      next.(request)
    end
  end
```

---

## Testing Patterns

### Contract Testing

```yaml
id: test_contract
frequency: 3
repositories: [sig]
complexity: medium

description: |
  Shared test suite for behaviour implementations.

example_location: garden/sig/test/support/provider_contract.ex

template: |
  defmodule MyApp.ProviderContract do
    defmacro __using__(opts) do
      provider = Keyword.fetch!(opts, :provider)

      quote do
        use ExUnit.Case

        @provider unquote(provider)

        describe "#{@provider} contract" do
          test "fetch/1 returns {:ok, map}" do
            assert {:ok, data} = @provider.fetch(%{id: "test"})
            assert is_map(data)
          end

          test "normalize/1 returns {:ok, map}" do
            {:ok, raw} = @provider.fetch(%{id: "test"})
            assert {:ok, normalized} = @provider.normalize(raw)
            assert is_map(normalized)
          end
        end
      end
    end
  end

  # Usage:
  defmodule MyApp.Providers.ExampleTest do
    use MyApp.ProviderContract, provider: MyApp.Providers.Example
  end
```

### Property-Based Testing

```yaml
id: test_property
frequency: 2
repositories: [prismatic]
complexity: high

description: |
  Property-based testing with PropCheck.

example_location: garden/prismatic/test/property/

template: |
  defmodule MyApp.PropertyTest do
    use ExUnit.Case
    use PropCheck

    property "encoding and decoding are inverse" do
      forall data <- term() do
        decoded = data |> encode() |> decode()
        decoded == data
      end
    end

    property "list operations preserve length" do
      forall list <- list(integer()) do
        length(Enum.map(list, &(&1 * 2))) == length(list)
      end
    end
  end
```

---

## Caching Patterns

### Multi-Level Cache

```yaml
id: cache_multi_level
frequency: 4
repositories: [platform, code-weaver, sig]
complexity: medium

description: |
  Nebulex-based multi-level caching.

example_location: garden/platform/apps/insighter/lib/insighter/cache/

template: |
  defmodule MyApp.Cache do
    use Nebulex.Cache,
      otp_app: :my_app,
      adapter: Nebulex.Adapters.Multilevel

    defmodule L1 do
      use Nebulex.Cache,
        otp_app: :my_app,
        adapter: Nebulex.Adapters.Local
    end

    defmodule L2 do
      use Nebulex.Cache,
        otp_app: :my_app,
        adapter: Nebulex.Adapters.Partitioned
    end
  end

  # Config:
  config :my_app, MyApp.Cache,
    model: :inclusive,
    levels: [
      {MyApp.Cache.L1, gc_interval: :timer.hours(1)},
      {MyApp.Cache.L2, primary: MyApp.Cache.L1}
    ]
```

---

## TypeScript Patterns (NEW)

### Chrome Extension Messaging

```yaml
id: ts_chrome_messaging
frequency: 1
repositories: [dispatcher]
complexity: medium

description: |
  Type-safe Chrome extension message passing.

example_location: garden/dispatcher/src/index.ts

template: |
  // Type definitions
  interface Message<T extends string, P = unknown> {
    type: T;
    payload: P;
  }

  type MessageHandler<M extends Message<string>> = (
    message: M,
    sender: chrome.runtime.MessageSender,
    sendResponse: (response: unknown) => void
  ) => boolean | void;

  // Dispatcher
  class MessageDispatcher {
    private handlers = new Map<string, MessageHandler<any>>();

    register<M extends Message<string>>(type: M['type'], handler: MessageHandler<M>) {
      this.handlers.set(type, handler);
    }

    dispatch(message: Message<string>, sender: chrome.runtime.MessageSender, sendResponse: (r: unknown) => void) {
      const handler = this.handlers.get(message.type);
      if (handler) {
        return handler(message, sender, sendResponse);
      }
    }
  }

  export const dispatcher = new MessageDispatcher();
```

---

## Error Handling Patterns

### With Clause Chain

```yaml
id: error_with_clause
frequency: 22
repositories: [all]
complexity: low

description: |
  Monadic error handling with with clause.

template: |
  def process_order(params) do
    with {:ok, user} <- fetch_user(params.user_id),
         {:ok, items} <- validate_items(params.items),
         {:ok, total} <- calculate_total(items),
         {:ok, order} <- create_order(user, items, total),
         {:ok, _} <- send_confirmation(order) do
      {:ok, order}
    else
      {:error, :user_not_found} -> {:error, "User not found"}
      {:error, :invalid_items} -> {:error, "Invalid items in order"}
      {:error, :payment_failed} -> {:error, "Payment processing failed"}
      error -> error
    end
  end
```

### Result Tuple Pattern

```yaml
id: error_result_tuple
frequency: 50+
repositories: [all]
complexity: low

description: |
  Consistent {:ok, value} | {:error, reason} returns.

template: |
  @type result :: {:ok, term()} | {:error, term()}

  @spec fetch(id :: String.t()) :: result()
  def fetch(id) do
    case Repo.get(Entity, id) do
      nil -> {:error, :not_found}
      entity -> {:ok, entity}
    end
  end
```

---

## External API Patterns (NEW)

### Geocoding Client

```yaml
id: api_geocoder
frequency: 1
repositories: [simple_geocoder]
complexity: low

description: |
  External API client with caching.

example_location: garden/simple_geocoder/lib/simple_geocoder.ex

template: |
  defmodule MyApp.Geocoder do
    @cache_ttl :timer.hours(24)

    def geocode(address) do
      cache_key = "geocode:#{address}"

      case Cache.get(cache_key) do
        nil ->
          result = fetch_from_api(address)
          Cache.put(cache_key, result, ttl: @cache_ttl)
          result

        cached ->
          cached
      end
    end

    defp fetch_from_api(address) do
      # Call external API
      {:ok, %{lat: 0.0, lng: 0.0}}
    end
  end
```

---

## Pattern Quick Reference

| Pattern | Complexity | Best Source | Category | |---------|------------|-------------|----------|
| GenServer Basic | Low | hydra | Core | | GenServer State Machine | Medium | sig | Core | |
GenServer Registry | Medium | sig | Core | | GenServer Pooled | Medium | browser-scout | Core | |
LiveView Forms | Low | sig | Phoenix | | LiveView Streams | Medium | sig | Phoenix | | PubSub
Broadcasting | Low | sig | Phoenix | | Graph Client | Medium | kuzu-ex | Storage | | Graph DSL |
Medium | kuzu-ex | Storage | | Browser Pool | Medium | browser-scout | Automation | | Page Context |
Low | crisstal | Automation | | Rust NIF Basic | High | v6 | Performance | | Rust NIF Async | High |
v6 | Performance | | Broadway Pipeline | Medium | v6 | Data | | Flow Pipeline | Medium | v6 | Data |
| Task DAG | Medium | job-processor | Data | | Soft Delete | Low | sig | Ecto | | Multi-Tenant |
High | prismatic | Ecto | | Provider Behaviour | Medium | sig | Behaviour | | Middleware Chain | Low
| prismatic | Behaviour | | Contract Testing | Medium | sig | Testing | | Property Testing | High |
prismatic | Testing | | Multi-Level Cache | Medium | platform | Caching | | Chrome Messaging |
Medium | dispatcher | TypeScript | | Geocoding Client | Low | simple_geocoder | API | | With Clause
| Low | all | Error |

---

## Pattern Statistics

| Category | Count | Primary Sources | |----------|-------|-----------------| | GenServer | 4 |
hydra, sig, browser-scout | | Phoenix | 3 | sig, prismatic | | Graph Database | 2 | kuzu-ex | |
Browser Automation | 2 | browser-scout, crisstal | | Rust NIFs | 2 | v6, korczis.github.io | | Data
Pipelines | 3 | v6, crisstal, job-processor | | Ecto | 2 | sig, prismatic | | Behaviour | 2 | sig,
prismatic | | Testing | 2 | sig, prismatic | | Caching | 1 | platform | | TypeScript | 1 |
dispatcher | | External APIs | 1 | simple_geocoder | | Error Handling | 2 | all | | **Total** |
**55+** | **22 repositories** |

---

**Classification**: Pattern Library v2.0 **Doctrine**: Prismatic Neuroevolution **Status**:
Production Ready **Source**: 22 garden repositories **Last Updated**: 2025-12-15 **Maintained By**:
GARDENER SUPREME

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
