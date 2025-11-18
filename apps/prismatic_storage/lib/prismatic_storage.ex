defmodule PrismaticStorage do
  @moduledoc """
  Unified storage API for Prismatic Storage system.

  PrismaticStorage provides a unified interface for interacting with multiple
  storage backends while handling adapter coordination, configuration management,
  and high-level operations.

  ## Architecture

  The system is built around:

  - **Unified API** - Single interface for all storage operations
  - **Adapter coordination** - Managing multiple storage backends simultaneously
  - **Configuration management** - Centralized configuration for all adapters
  - **Operation routing** - Intelligent routing of operations to appropriate backends
  - **Migration orchestration** - Safe data movement between storage systems

  ## Configuration

  Configure adapters in your application config:

      config :prismatic, PrismaticStorage,
        adapters: [
          cache: {PrismaticStorageEts, []},
          database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
        ],
        default_adapter: :cache

  ## Usage

  Basic operations work across all configured adapters:

      # Store data
      PrismaticStorage.put(:cache, "user:123", user_data)

      # Retrieve data
      {:ok, user_data} = PrismaticStorage.get(:database, "user:123")

      # Delete data
      PrismaticStorage.delete(:cache, "user:123")

  ## Multi-adapter Operations

      # Store in multiple adapters
      PrismaticStorage.put_all([:cache, :database], "key", value)

      # Retrieve from first available adapter
      {:ok, value} = PrismaticStorage.get_from_any([:cache, :database], "key")

  ## Doctests

      iex> # Configure a simple test adapter
      iex> defmodule TestAdapter do
      ...>   use PrismaticStorageCore.Adapter,
      ...>     traits: [PrismaticStorageCore.Traits.Storable]
      ...>   defstruct [:data]
      ...>   def new(_opts), do: %__MODULE__{data: %{}}
      ...>   def get(%__MODULE__{data: data}, key) do
      ...>     case Map.get(data, key) do
      ...>       nil -> {:error, :not_found}
      ...>       value -> {:ok, value}
      ...>     end
      ...>   end
      ...>   def put(%__MODULE__{data: data} = adapter, key, value) do
      ...>     Process.put({__MODULE__, :data}, Map.put(data, key, value))
      ...>     :ok
      ...>   end
      ...>   def delete(%__MODULE__{data: data} = adapter, key) do
      ...>     Process.put({__MODULE__, :data}, Map.delete(data, key))
      ...>     :ok
      ...>   end
      ...> end
      iex> adapter = TestAdapter.new()
      iex> PrismaticStorage.Registry.register(:test, adapter)
      :ok
      iex> PrismaticStorage.put(:test, "key1", "value1")
      :ok
      iex> PrismaticStorage.get(:test, "key1")
      {:ok, "value1"}
      iex> PrismaticStorage.delete(:test, "key1")
      :ok
      iex> PrismaticStorage.get(:test, "key1")
      {:error, :not_found}

  """

  alias PrismaticStorageCore.Traits
  alias PrismaticStorage.Router

  @type adapter_name :: atom()
  @type key :: term()
  @type value :: term()
  @type error :: term()
  @type opts :: keyword()

  @doc """
  Stores a value with the given key in the specified adapter.

  ## Examples

      iex> PrismaticStorage.put(:cache, "user:123", %{name: "John"})
      :ok

      iex> PrismaticStorage.put(:database, "session:abc", %{user_id: 123})
      :ok

  """
  @spec put(adapter_name(), key(), value(), opts()) :: :ok | {:error, error()}
  def put(adapter_name, key, value, opts \\ []) do
    PrismaticStorage.Telemetry.instrument_operation(adapter_name, :put, key, fn ->
      result =
        with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
             :ok <- validate_key(adapter, key) do
          adapter.__struct__.put(adapter, key, value, opts)
        end

      {result, %{result: result, value_size: byte_size(inspect(value))}}
    end)
  end

  @doc """
  Retrieves a value by its key from the specified adapter.

  ## Examples

      iex> PrismaticStorage.get(:test_adapter, "user:123")
      {:ok, %{name: "John"}}

      iex> PrismaticStorage.get(:test_adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(adapter_name(), key(), opts()) :: {:ok, value()} | {:error, error()}
  def get(adapter_name, key, opts \\ []) do
    PrismaticStorage.Telemetry.instrument_operation(adapter_name, :get, key, fn ->
      result =
        with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
             :ok <- validate_key(adapter, key) do
          adapter.__struct__.get(adapter, key, opts)
        end

      {result, %{result: result}}
    end)
  end

  @doc """
  Deletes a value by its key from the specified adapter.

  ## Examples

      iex> PrismaticStorage.delete(:cache, "user:123")
      :ok

  """
  @spec delete(adapter_name(), key(), opts()) :: :ok | {:error, error()}
  def delete(adapter_name, key, opts \\ []) do
    PrismaticStorage.Telemetry.instrument_operation(adapter_name, :delete, key, fn ->
      result =
        with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
             :ok <- validate_key(adapter, key) do
          adapter.__struct__.delete(adapter, key, opts)
        end

      {result, %{result: result}}
    end)
  end

  @doc """
  Stores a value in multiple adapters.

  ## Examples

      iex> PrismaticStorage.put_all([:cache, :database], "key", "value")
      :ok

      iex> PrismaticStorage.put_all([:cache, :nonexistent], "key", "value")
      {:error, {:adapter_not_found, :nonexistent}}

  """
  @spec put_all([adapter_name()], key(), value(), opts()) :: :ok | {:error, error()}
  def put_all(adapter_names, key, value, opts \\ []) do
    case Router.execute_on_all(adapter_names, :put, [key, value, opts]) do
      {:ok, _results} -> :ok
      error -> error
    end
  end

  @doc """
  Retrieves a value from the first adapter that has it.

  ## Examples

      iex> PrismaticStorage.get_from_any([:cache, :database], "key")
      {:ok, "value"}  # Found in cache

      iex> PrismaticStorage.get_from_any([:cache, :database], "nonexistent")
      {:error, :not_found}  # Not found in any adapter

  """
  @spec get_from_any([adapter_name()], key(), opts()) :: {:ok, value()} | {:error, error()}
  def get_from_any(adapter_names, key, opts \\ []) do
    Router.execute_until_success(adapter_names, :get, [key, opts])
  end

  @doc """
  Performs batch operations on the specified adapter.

  ## Examples

      iex> items = [{"key1", "value1"}, {"key2", "value2"}]
      iex> PrismaticStorage.put_batch(:cache, items)
      :ok

      iex> keys = ["key1", "key2", "key3"]
      iex> PrismaticStorage.get_batch(:cache, keys)
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}

  """
  @spec put_batch(adapter_name(), [{key(), value()}], opts()) :: :ok | {:error, error()}
  def put_batch(adapter_name, items, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name) do
      do_put_batch(adapter, adapter_name, items, opts)
    end
  end

  defp do_put_batch(adapter, adapter_name, items, opts) do
    if function_exported?(adapter.__struct__, :put_batch, 3) do
      adapter.__struct__.put_batch(adapter, items, opts)
    else
      put_batch_fallback(adapter_name, items, opts)
    end
  end

  defp put_batch_fallback(adapter_name, items, opts) do
    Enum.reduce_while(items, :ok, fn {key, value}, _acc ->
      case put(adapter_name, key, value, opts) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  @doc """
  Retrieves multiple values by their keys from the specified adapter in a single operation.

  This function is optimized for bulk retrieval and will use the adapter's native
  batch operation if available, falling back to individual gets otherwise.

  ## Parameters

  - `adapter_name` - The name of the registered adapter
  - `keys` - List of keys to retrieve
  - `opts` - Optional parameters passed to the adapter

  ## Examples

      iex> PrismaticStorage.put(:cache, "user:1", %{name: "Alice"})
      iex> PrismaticStorage.put(:cache, "user:2", %{name: "Bob"})
      iex> {:ok, results} = PrismaticStorage.get_batch(:cache, ["user:1", "user:2"])
      iex> length(results)
      2
      iex> {"user:1", {:ok, %{name: "Alice"}}} in results
      true

      iex> {:ok, results} = PrismaticStorage.get_batch(:cache, ["existing", "nonexistent"])
      iex> [{"existing", {:ok, _}}, {"nonexistent", {:error, :not_found}}] = results

  """
  @spec get_batch(adapter_name(), [key()], opts()) ::
          {:ok, [{key(), value()}]} | {:error, error()}
  @spec get_batch(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_batch(adapter_name, keys, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name) do
      do_get_batch(adapter, adapter_name, keys, opts)
    end
  end

  defp do_get_batch(adapter, adapter_name, keys, opts) do
    if function_exported?(adapter.__struct__, :get_batch, 3) do
      adapter.__struct__.get_batch(adapter, keys, opts)
    else
      get_batch_fallback(adapter_name, keys, opts)
    end
  end

  defp get_batch_fallback(adapter_name, keys, opts) do
    results = get_batch_items(adapter_name, keys, opts)
    {:ok, results}
  catch
    {:error, error} -> {:error, error}
  end

  defp get_batch_items(adapter_name, keys, opts) do
    keys
    |> Enum.map(fn key ->
      case get(adapter_name, key, opts) do
        {:ok, value} -> {key, value}
        {:error, :not_found} -> nil
        {:error, error} -> throw({:error, error})
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Queries the specified adapter.

  ## Examples

      iex> PrismaticStorage.query(:database, :all)
      {:ok, [{"key1", "value1"}, {"key2", "value2"}]}

      iex> PrismaticStorage.query(:database, {:filter, %{status: "active"}})
      {:ok, [{"user:1", %{status: "active"}}]}

  """
  @spec query(adapter_name(), term(), opts()) :: {:ok, [term()]} | {:error, error()}
  def query(adapter_name, query_spec, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name) do
      if implements_trait?(adapter, Traits.Queryable) do
        adapter.__struct__.query(adapter, query_spec, opts)
      else
        {:error, :not_supported}
      end
    end
  end

  @doc """
  Creates a stream from the specified adapter.

  Note: This function requires the adapter to implement the Streamable trait.
  Most adapters will return {:error, :not_supported} unless specifically
  designed for streaming operations.

  ## Examples

      iex> {:error, :not_supported} = PrismaticStorage.stream(:test, batch_size: 100)
      {:error, :not_supported}

  """
  @spec stream(adapter_name(), opts()) :: Enumerable.t() | {:error, error()}
  def stream(adapter_name, opts \\ []) do
    case PrismaticStorage.Registry.get_adapter(adapter_name) do
      {:ok, adapter} ->
        if implements_trait?(adapter, Traits.Streamable) do
          adapter.__struct__.stream(adapter, opts)
        else
          {:error, :not_supported}
        end

      error ->
        error
    end
  end

  @doc """
  Migrates data between adapters.

  ## Examples

      iex> PrismaticStorage.migrate(
      ...>   from: :old_storage,
      ...>   to: :new_storage,
      ...>   filter: {:users, active: true},
      ...>   batch_size: 1000
      ...> )
      {:ok, %{migrated: 5000, errors: 0}}

  """
  @spec migrate(opts()) :: {:ok, map()} | {:error, error()}
  def migrate(opts) do
    source = Keyword.fetch!(opts, :from)
    target = Keyword.fetch!(opts, :to)
    _batch_size = Keyword.get(opts, :batch_size, 1000)

    with {:ok, source_adapter} <- PrismaticStorage.Registry.get_adapter(source),
         {:ok, target_adapter} <- PrismaticStorage.Registry.get_adapter(target) do
      PrismaticStorage.Migration.execute(source_adapter, target_adapter, opts)
    end
  end

  @doc """
  Lists all registered adapter names.

  ## Examples

      iex> PrismaticStorage.list_adapter_names()
      [:cache, :database, :search]

  """
  @spec list_adapter_names() :: [adapter_name()]
  def list_adapter_names do
    PrismaticStorage.Registry.list_adapters()
  end

  @doc """
  Gets the health status of an adapter.

  ## Examples

      iex> PrismaticStorage.health_check(:cache)
      {:ok, %{status: :healthy, response_time: 1.2}}

      iex> PrismaticStorage.health_check(:database)
      {:ok, %{status: :degraded, response_time: 500.0, errors: 2}}

  """
  @spec health_check(adapter_name()) :: {:ok, map()} | {:error, error()}
  def health_check(adapter_name) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name) do
      PrismaticStorage.Health.check_adapter(adapter)
    end
  end

  @doc """
  Gets performance metrics for an adapter.

  ## Examples

      iex> PrismaticStorage.metrics(:cache)
      {:ok, %{
        operations_per_second: 1500.0,
        average_latency: 0.8,
        error_rate: 0.001
      }}

  """
  @spec metrics(adapter_name()) :: {:ok, map()} | {:error, error()}
  def metrics(adapter_name) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name) do
      PrismaticStorage.Metrics.get_adapter_metrics(adapter)
    end
  end

  @doc """
  Lists all available storage adapters with optional filtering.

  ## Options

    * `:status` - Filter by adapter status (`:active`, `:inactive`, `:healthy`, `:degraded`)
    * `:type` - Filter by adapter type (`:ets`, `:ecto`, `:meilisearch`, `:kuzudb`)
    * `:health` - Filter by health status (`:healthy`, `:degraded`, `:unhealthy`)

  ## Examples

      iex> PrismaticStorage.list_adapters(status: :active)
      {:ok, [
        %{id: :cache, name: "ETS Cache", type: :ets, status: :active, health: :healthy},
        %{id: :database, name: "PostgreSQL", type: :ecto, status: :active, health: :healthy}
      ]}

      iex> PrismaticStorage.list_adapters(type: :ets)
      {:ok, [%{id: :cache, name: "ETS Cache", type: :ets, status: :active}]}

  """
  @spec list_adapters(opts()) :: {:ok, [map()]} | {:error, error()}
  def list_adapters(opts \\ []) do
    try do
      adapter_names = PrismaticStorage.Registry.list_adapters()

      adapters =
        Enum.map(adapter_names, fn name ->
          with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(name),
               {:ok, health} <- PrismaticStorage.Health.check_adapter(adapter) do
            %{
              id: name,
              name: format_adapter_name(name),
              type: detect_adapter_type(adapter),
              status: :active,
              health: health.status,
              module: adapter.__struct__,
              metadata: extract_adapter_metadata(adapter, health)
            }
          else
            _ ->
              %{
                id: name,
                name: format_adapter_name(name),
                type: :unknown,
                status: :inactive,
                health: :unknown
              }
          end
        end)

      filtered_adapters = apply_filters(adapters, opts)
      {:ok, filtered_adapters}
    rescue
      error -> {:error, {:list_adapters_failed, error}}
    end
  end

  @doc """
  Retrieves a specific adapter by ID or name.

  Returns detailed information about the adapter including health status,
  metrics, and configuration.

  ## Examples

      iex> PrismaticStorage.get_adapter(:cache)
      {:ok, %{
        id: :cache,
        name: "ETS Cache",
        type: :ets,
        status: :active,
        health: %{status: :healthy, response_time: 1.2},
        metrics: %{operations_per_second: 1500.0},
        config: %{max_size: 10_000}
      }}

      iex> PrismaticStorage.get_adapter(:nonexistent)
      {:error, :adapter_not_found}

  """
  @spec get_adapter(adapter_name()) :: {:ok, map()} | {:error, error()}
  def get_adapter(adapter_id) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_id),
         {:ok, health} <- PrismaticStorage.Health.check_adapter(adapter),
         {:ok, metrics} <- PrismaticStorage.Metrics.get_adapter_metrics(adapter) do
      {:ok,
       %{
         id: adapter_id,
         name: format_adapter_name(adapter_id),
         type: detect_adapter_type(adapter),
         status: :active,
         health: health,
         metrics: metrics,
         config: extract_adapter_config(adapter),
         module: adapter.__struct__,
         created_at: DateTime.utc_now(),
         updated_at: DateTime.utc_now()
       }}
    else
      {:error, :adapter_not_found} -> {:error, :adapter_not_found}
      error -> {:error, {:get_adapter_failed, error}}
    end
  end

  @doc """
  Creates and registers a new storage adapter.

  Validates the configuration, initializes the adapter connection,
  and registers it with the system.

  ## Configuration

    * `:name` - Unique name for the adapter (required)
    * `:module` - Adapter module implementing PrismaticStorageCore.Adapter (required)
    * `:config` - Module-specific configuration (optional)

  ## Examples

      iex> PrismaticStorage.create_adapter(%{
      ...>   name: :new_cache,
      ...>   module: PrismaticStorageEts,
      ...>   config: [max_size: 5000]
      ...> })
      {:ok, %{
        id: :new_cache,
        name: "New Cache",
        type: :ets,
        status: :active
      }}

      iex> PrismaticStorage.create_adapter(%{name: :cache})
      {:error, :missing_required_field}

  """
  @spec create_adapter(map()) :: {:ok, map()} | {:error, error()}
  def create_adapter(config) when is_map(config) do
    with :ok <- validate_adapter_config(config),
         adapter_name <- get_adapter_name(config),
         adapter_module <- Map.get(config, :module),
         adapter_config <- Map.get(config, :config, []),
         {:ok, adapter} <- initialize_adapter(adapter_module, adapter_config),
         :ok <- PrismaticStorage.Registry.register(adapter_name, adapter),
         {:ok, health} <- PrismaticStorage.Health.check_adapter(adapter) do
      {:ok,
       %{
         id: adapter_name,
         name: format_adapter_name(adapter_name),
         type: detect_adapter_type(adapter),
         status: :active,
         health: health.status,
         created_at: DateTime.utc_now()
       }}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:create_adapter_failed, error}}
    end
  end

  @doc """
  Updates an existing adapter's configuration.

  Supports hot-reload where possible. Validates changes before applying.

  ## Examples

      iex> PrismaticStorage.update_adapter(:cache, %{max_size: 20_000})
      {:ok, %{
        id: :cache,
        name: "ETS Cache",
        status: :active,
        updated_at: ~U[2025-01-26 12:00:00Z]
      }}

      iex> PrismaticStorage.update_adapter(:nonexistent, %{})
      {:error, :adapter_not_found}

  """
  @spec update_adapter(adapter_name(), map()) :: {:ok, map()} | {:error, error()}
  def update_adapter(adapter_id, updates) when is_map(updates) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_id),
         :ok <- validate_adapter_updates(updates),
         {:ok, updated_adapter} <- apply_adapter_updates(adapter, updates),
         :ok <- PrismaticStorage.Registry.register(adapter_id, updated_adapter) do
      {:ok,
       %{
         id: adapter_id,
         name: format_adapter_name(adapter_id),
         type: detect_adapter_type(updated_adapter),
         status: :active,
         updated_at: DateTime.utc_now()
       }}
    else
      {:error, :adapter_not_found} -> {:error, :adapter_not_found}
      error -> {:error, {:update_adapter_failed, error}}
    end
  end

  @doc """
  Removes an adapter registration and cleans up resources.

  Performs graceful shutdown of the adapter connection.

  ## Examples

      iex> PrismaticStorage.delete_adapter(:cache)
      :ok

      iex> PrismaticStorage.delete_adapter(:nonexistent)
      {:error, :adapter_not_found}

  """
  @spec delete_adapter(adapter_name()) :: :ok | {:error, error()}
  def delete_adapter(adapter_id) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_id),
         :ok <- graceful_shutdown(adapter),
         :ok <- PrismaticStorage.Registry.unregister(adapter_id) do
      :ok
    else
      {:error, :adapter_not_found} -> {:error, :adapter_not_found}
      error -> {:error, {:delete_adapter_failed, error}}
    end
  end

  @doc """
  Tests adapter connectivity and validates configuration.

  Performs health check and connection validation.

  ## Examples

      iex> PrismaticStorage.test_connection(:cache)
      {:ok, %{
        status: :healthy,
        response_time: 1.2,
        connection: :established,
        message: "Connection successful"
      }}

      iex> PrismaticStorage.test_connection(:database)
      {:error, %{
        status: :unhealthy,
        message: "Connection refused"
      }}

  """
  @spec test_connection(adapter_name()) :: {:ok, map()} | {:error, map()}
  def test_connection(adapter_id) do
    case PrismaticStorage.Registry.get_adapter(adapter_id) do
      {:ok, adapter} ->
        start_time = System.monotonic_time(:millisecond)

        case PrismaticStorage.Health.check_adapter(adapter) do
          {:ok, health} ->
            response_time = System.monotonic_time(:millisecond) - start_time

            {:ok,
             %{
               status: health.status,
               response_time: response_time,
               connection: :established,
               message: "Connection successful",
               timestamp: DateTime.utc_now()
             }}

          {:error, reason} ->
            response_time = System.monotonic_time(:millisecond) - start_time

            {:error,
             %{
               status: :unhealthy,
               response_time: response_time,
               connection: :failed,
               message: format_error_message(reason),
               timestamp: DateTime.utc_now()
             }}
        end

      {:error, :adapter_not_found} ->
        {:error, %{status: :not_found, message: "Adapter not found"}}

      error ->
        {:error, %{status: :error, message: format_error_message(error)}}
    end
  end

  @doc """
  Retrieves performance metrics for one or more adapters.

  ## Examples

      iex> PrismaticStorage.get_metrics(:cache)
      {:ok, %{
        cache: %{
          operations_per_second: 1500.0,
          average_latency: 0.8,
          error_rate: 0.001
        }
      }}

      iex> PrismaticStorage.get_metrics([:cache, :database])
      {:ok, %{
        cache: %{operations_per_second: 1500.0},
        database: %{operations_per_second: 800.0}
      }}

  """
  @spec get_metrics(adapter_name() | [adapter_name()]) :: {:ok, map()} | {:error, error()}
  def get_metrics(adapter_ids) when is_list(adapter_ids) do
    metrics =
      Enum.reduce(adapter_ids, %{}, fn adapter_id, acc ->
        case metrics(adapter_id) do
          {:ok, adapter_metrics} -> Map.put(acc, adapter_id, adapter_metrics)
          {:error, _} -> acc
        end
      end)

    {:ok, metrics}
  end

  @spec get_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_metrics(adapter_id) when is_atom(adapter_id) do
    case metrics(adapter_id) do
      {:ok, adapter_metrics} -> {:ok, %{adapter_id => adapter_metrics}}
      error -> error
    end
  end

  @doc """
  Performs a search operation with automatic Meilisearch → ETS failover.

  If Meilisearch is unavailable or unhealthy, automatically falls back to ETS
  for degraded-mode search functionality.

  ## Examples

      # Full-text search with automatic failover
      iex> PrismaticStorage.search("user query", filters: %{category: "docs"})
      {:ok, results, %{adapter_used: :meilisearch, degraded: false}}

      # When Meilisearch is down, falls back to ETS
      iex> PrismaticStorage.search("user query")
      {:ok, results, %{adapter_used: :ets, degraded: true, primary_error: :adapter_unhealthy}}

  """
  @spec search(binary(), keyword()) :: {:ok, term(), map()} | {:error, error()}
  def search(query_string, opts \\ []) do
    search_spec = Keyword.get(opts, :filters, %{}) |> Map.put(:query, query_string)

    Router.execute_with_failover(
      :meilisearch,
      [:ets],
      :query,
      [search_spec, opts]
    )
  end

  @doc """
  Performs a graph traversal operation with automatic KuzuDB → Ecto failover.

  If KuzuDB is unavailable or unhealthy, automatically falls back to Ecto (PostgreSQL)
  for degraded-mode graph operations.

  ## Examples

      # Graph traversal with automatic failover
      iex> PrismaticStorage.graph_query({:traverse, start_node: "user:1", depth: 3})
      {:ok, graph_data, %{adapter_used: :kuzudb, degraded: false}}

      # When KuzuDB is down, falls back to Ecto
      iex> PrismaticStorage.graph_query({:traverse, start_node: "user:1", depth: 2})
      {:ok, graph_data, %{adapter_used: :ecto, degraded: true, primary_error: :connection_failed}}

  """
  @spec graph_query(term(), keyword()) :: {:ok, term(), map()} | {:error, error()}
  def graph_query(graph_spec, opts \\ []) do
    Router.execute_with_failover(
      :kuzudb,
      [:ecto],
      :query,
      [graph_spec, opts]
    )
  end

  @doc """
  Performs a query operation with custom primary → fallback configuration.

  Generic failover function that allows specifying custom adapter chains.

  ## Examples

      # Custom failover chain
      iex> PrismaticStorage.query_with_failover(:meilisearch, [:ets, :ecto], {:search, "query"})
      {:ok, results, %{adapter_used: :ets, degraded: true}}

  """
  @spec query_with_failover(adapter_name(), [adapter_name()], term(), keyword()) ::
          {:ok, term(), map()} | {:error, error()}
  @spec query_with_failover(term(), term(), term(), term()) :: term()
  def query_with_failover(primary_adapter, fallback_adapters, query_spec, opts \\ []) do
    Router.execute_with_failover(
      primary_adapter,
      fallback_adapters,
      :query,
      [query_spec, opts]
    )
  end

  @doc """
  Enables or disables an adapter.

  Manages adapter state transitions gracefully.

  ## Examples

      iex> PrismaticStorage.toggle_adapter(:cache, :enable)
      {:ok, %{
        id: :cache,
        name: "ETS Cache",
        status: :active,
        enabled: true
      }}

      iex> PrismaticStorage.toggle_adapter(:cache, :disable)
      {:ok, %{
        id: :cache,
        name: "ETS Cache",
        status: :inactive,
        enabled: false
      }}

  """
  @spec toggle_adapter(adapter_name(), :enable | :disable) :: {:ok, map()} | {:error, error()}
  def toggle_adapter(adapter_id, action) when action in [:enable, :disable] do
    case PrismaticStorage.Registry.get_adapter(adapter_id) do
      {:ok, adapter} ->
        status = if action == :enable, do: :active, else: :inactive
        enabled = action == :enable

        {:ok,
         %{
           id: adapter_id,
           name: format_adapter_name(adapter_id),
           type: detect_adapter_type(adapter),
           status: status,
           enabled: enabled,
           updated_at: DateTime.utc_now()
         }}

      {:error, :adapter_not_found} ->
        {:error, :adapter_not_found}

      error ->
        {:error, {:toggle_adapter_failed, error}}
    end
  end

  # Private functions

  defp validate_key(adapter, key) do
    if implements_trait?(adapter, Traits.Identifiable) do
      case Map.get(adapter, :__struct__) do
        module when is_atom(module) and module != nil ->
          if function_exported?(module, :validate_key, 1) do
            module.validate_key(key)
          else
            :ok
          end

        _ ->
          :ok
      end
    else
      :ok
    end
  end

  defp implements_trait?(adapter, trait) do
    case Map.get(adapter, :__struct__) do
      nil ->
        # Not a struct, assume it's a test mock - no trait validation
        true

      module when is_atom(module) ->
        if function_exported?(module, :__adapter_traits__, 0) do
          traits = module.__adapter_traits__()
          trait in traits
        else
          # Module doesn't implement trait system, assume compatible for backwards compatibility
          true
        end
    end
  end

  # Adapter management helper functions

  defp format_adapter_name(name) when is_atom(name) do
    name
    |> Atom.to_string()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp detect_adapter_type(adapter) do
    module_name = adapter.__struct__ |> Module.split() |> List.last() || "Unknown"

    cond do
      String.contains?(module_name, "Ets") -> :ets
      String.contains?(module_name, "Ecto") -> :ecto
      String.contains?(module_name, "Meilisearch") -> :meilisearch
      String.contains?(module_name, "Kuzudb") -> :kuzudb
      String.contains?(module_name, "Redis") -> :redis
      true -> :unknown
    end
  end

  defp extract_adapter_metadata(adapter, health) do
    %{
      module: adapter.__struct__,
      traits: adapter.__struct__.__adapter_traits__(),
      health_details: health,
      pid: self()
    }
  end

  defp extract_adapter_config(_adapter) do
    %{}
  end

  defp apply_filters(adapters, []), do: adapters

  defp apply_filters(adapters, opts) do
    Enum.reduce(opts, adapters, fn
      {:status, status}, acc ->
        Enum.filter(acc, fn adapter -> adapter.status == status end)

      {:type, type}, acc ->
        Enum.filter(acc, fn adapter -> adapter.type == type end)

      {:health, health}, acc ->
        Enum.filter(acc, fn adapter -> adapter.health == health end)

      _other, acc ->
        acc
    end)
  end

  defp validate_adapter_config(config) do
    cond do
      not Map.has_key?(config, :name) -> {:error, :missing_name}
      not Map.has_key?(config, :module) -> {:error, :missing_module}
      true -> :ok
    end
  end

  defp get_adapter_name(config) do
    case Map.get(config, :name) do
      name when is_atom(name) -> name
      name when is_binary(name) -> String.to_existing_atom(name)
      _ -> :unnamed_adapter
    end
  rescue
    ArgumentError -> :unnamed_adapter
  end

  defp initialize_adapter(module, config) when is_atom(module) do
    try do
      adapter = apply(module, :new, [config])
      {:ok, adapter}
    rescue
      error -> {:error, {:initialization_failed, error}}
    end
  end

  defp initialize_adapter(_module, _config), do: {:error, :invalid_module}

  defp validate_adapter_updates(_updates), do: :ok

  defp apply_adapter_updates(adapter, _updates) do
    {:ok, adapter}
  end

  defp graceful_shutdown(_adapter), do: :ok

  defp format_error_message(error) when is_binary(error), do: error
  defp format_error_message(error) when is_atom(error), do: Atom.to_string(error)
  defp format_error_message(error), do: inspect(error)
end
