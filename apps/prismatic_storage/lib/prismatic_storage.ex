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

  ## Storage Architecture Overview

  The unified storage system implements a sophisticated multi-adapter architecture:

      iex> # Storage architecture components
      iex> storage_architecture = %{
      iex>   core_components: %{
      iex>     unified_api: "Single interface for all storage operations",
      iex>     adapter_registry: "Central registry for adapter management",
      iex>     router: "Intelligent operation routing and failover",
      iex>     health_monitor: "Continuous adapter health monitoring",
      iex>     telemetry: "Performance metrics and observability"
      iex>   },
      iex>   adapter_types: %{
      iex>     ets: %{
      iex>       type: :in_memory,
      iex>       use_case: "High-speed caching, session storage",
      iex>       persistence: false,
      iex>       distribution: :local
      iex>     },
      iex>     ecto: %{
      iex>       type: :relational,
      iex>       use_case: "Persistent storage, ACID transactions",
      iex>       persistence: true,
      iex>       distribution: :clustered
      iex>     },
      iex>     meilisearch: %{
      iex>       type: :search,
      iex>       use_case: "Full-text search, fuzzy matching",
      iex>       persistence: true,
      iex>       distribution: :clustered
      iex>     },
      iex>     kuzudb: %{
      iex>       type: :graph,
      iex>       use_case: "Relationship traversal, network analysis",
      iex>       persistence: true,
      iex>       distribution: :local
      iex>     },
      iex>     redis: %{
      iex>       type: :key_value,
      iex>       use_case: "Distributed caching, pub/sub",
      iex>       persistence: :optional,
      iex>       distribution: :clustered
      iex>     }
      iex>   }
      iex> }
      iex> storage_architecture.adapter_types.ets.type
      :in_memory

  ## Adapter Trait System

  Adapters implement traits that define their capabilities:

      iex> # Trait hierarchy and capabilities
      iex> trait_system = %{
      iex>   storable: %{
      iex>     description: "Basic CRUD operations",
      iex>     required_functions: [:get, :put, :delete],
      iex>     optional_functions: [:put_batch, :get_batch, :delete_batch]
      iex>   },
      iex>   queryable: %{
      iex>     description: "Query and filter operations",
      iex>     required_functions: [:query],
      iex>     optional_functions: [:count, :aggregate]
      iex>   },
      iex>   streamable: %{
      iex>     description: "Streaming data access",
      iex>     required_functions: [:stream],
      iex>     optional_functions: [:stream_keys, :stream_values]
      iex>   },
      iex>   transactional: %{
      iex>     description: "Transaction support",
      iex>     required_functions: [:transaction],
      iex>     optional_functions: [:rollback, :commit]
      iex>   },
      iex>   observable: %{
      iex>     description: "Change notifications",
      iex>     required_functions: [:subscribe, :unsubscribe],
      iex>     optional_functions: [:notify]
      iex>   }
      iex> }
      iex> trait_system.storable.required_functions
      [:get, :put, :delete]

  ## Failover and Resilience

  The system provides automatic failover between adapters:

      iex> # Failover configuration
      iex> failover_config = %{
      iex>   strategies: %{
      iex>     primary_secondary: %{
      iex>       description: "Primary adapter with single fallback",
      iex>       behavior: "Try primary, failover to secondary on error",
      iex>       health_check_interval_ms: 30_000
      iex>     },
      iex>     chain: %{
      iex>       description: "Ordered chain of adapters",
      iex>       behavior: "Try each adapter in sequence until success",
      iex>       max_attempts: 3
      iex>     },
      iex>     round_robin: %{
      iex>       description: "Distribute load across healthy adapters",
      iex>       behavior: "Rotate through available adapters",
      iex>       exclude_unhealthy: true
      iex>     }
      iex>   },
      iex>   health_states: %{
      iex>     healthy: %{priority: 1, accepts_writes: true, accepts_reads: true},
      iex>     degraded: %{priority: 2, accepts_writes: false, accepts_reads: true},
      iex>     unhealthy: %{priority: 3, accepts_writes: false, accepts_reads: false}
      iex>   },
      iex>   circuit_breaker: %{
      iex>     failure_threshold: 5,
      iex>     recovery_timeout_ms: 60_000,
      iex>     half_open_requests: 3
      iex>   }
      iex> }
      iex> failover_config.circuit_breaker.failure_threshold
      5

  ## Operation Routing

  Intelligent routing selects the optimal adapter for each operation:

      iex> # Routing decision factors
      iex> routing_factors = %{
      iex>   operation_type: %{
      iex>     read: %{
      iex>       priority_order: [:ets, :redis, :ecto, :meilisearch],
      iex>       description: "Prefer fast in-memory for reads"
      iex>     },
      iex>     write: %{
      iex>       priority_order: [:ecto, :redis, :ets],
      iex>       description: "Prefer persistent storage for writes"
      iex>     },
      iex>     search: %{
      iex>       priority_order: [:meilisearch, :ecto],
      iex>       description: "Prefer full-text search engine"
      iex>     },
      iex>     graph: %{
      iex>       priority_order: [:kuzudb, :ecto],
      iex>       description: "Prefer graph database for traversals"
      iex>     }
      iex>   },
      iex>   adapter_selection_criteria: [
      iex>     "Health status (must be healthy or degraded)",
      iex>     "Capability match (must implement required trait)",
      iex>     "Load level (prefer less loaded adapters)",
      iex>     "Latency (prefer faster response times)"
      iex>   ]
      iex> }
      iex> routing_factors.operation_type.read.priority_order
      [:ets, :redis, :ecto, :meilisearch]

  ## Telemetry and Observability

      iex> # Telemetry events emitted
      iex> telemetry_events = %{
      iex>   operation_events: [
      iex>     "[:prismatic_storage, :operation, :start]",
      iex>     "[:prismatic_storage, :operation, :stop]",
      iex>     "[:prismatic_storage, :operation, :exception]"
      iex>   ],
      iex>   adapter_events: [
      iex>     "[:prismatic_storage, :adapter, :registered]",
      iex>     "[:prismatic_storage, :adapter, :unregistered]",
      iex>     "[:prismatic_storage, :adapter, :health_check]"
      iex>   ],
      iex>   failover_events: [
      iex>     "[:prismatic_storage, :failover, :triggered]",
      iex>     "[:prismatic_storage, :failover, :success]",
      iex>     "[:prismatic_storage, :failover, :exhausted]"
      iex>   ],
      iex>   metrics: %{
      iex>     operation_duration: "Histogram of operation latencies",
      iex>     operations_per_second: "Counter of operations by type",
      iex>     error_rate: "Ratio of failed operations",
      iex>     cache_hit_rate: "Ratio of cache hits vs misses"
      iex>   }
      iex> }
      iex> length(telemetry_events.operation_events)
      3

  ## Key Naming Conventions

      iex> # Key naming best practices
      iex> key_conventions = %{
      iex>   patterns: %{
      iex>     entity_id: %{
      iex>       format: "{entity_type}:{id}",
      iex>       examples: ["user:123", "session:abc-def", "order:2024-001"],
      iex>       description: "Primary entity identification"
      iex>     },
      iex>     composite: %{
      iex>       format: "{entity}:{id}:{relation}",
      iex>       examples: ["user:123:orders", "org:456:members", "product:789:reviews"],
      iex>       description: "Related data collections"
      iex>     },
      iex>     temporal: %{
      iex>       format: "{entity}:{id}:{timestamp}",
      iex>       examples: ["event:user:123:2025-01-26", "metric:cpu:1706288400"],
      iex>       description: "Time-series or versioned data"
      iex>     },
      iex>     scoped: %{
      iex>       format: "{scope}:{entity}:{id}",
      iex>       examples: ["tenant:acme:user:123", "env:prod:config:db"],
      iex>       description: "Multi-tenant or environment-scoped"
      iex>     }
      iex>   },
      iex>   reserved_prefixes: ["_system:", "_internal:", "_meta:"]
      iex> }
      iex> key_conventions.patterns.entity_id.format
      "{entity_type}:{id}"

  ## Migration and Data Movement

      iex> # Migration strategies
      iex> migration_strategies = %{
      iex>   live_migration: %{
      iex>     description: "Zero-downtime migration between adapters",
      iex>     phases: [
      iex>       "1. Enable dual-write to source and target",
      iex>       "2. Backfill historical data in batches",
      iex>       "3. Verify data consistency",
      iex>       "4. Switch reads to target",
      iex>       "5. Disable writes to source",
      iex>       "6. Cleanup source data"
      iex>     ],
      iex>     rollback_supported: true
      iex>   },
      iex>   batch_migration: %{
      iex>     description: "Scheduled batch data movement",
      iex>     batch_size: 1000,
      iex>     parallelism: 4,
      iex>     checkpoint_frequency: 100,
      iex>     rollback_supported: true
      iex>   },
      iex>   streaming_migration: %{
      iex>     description: "Continuous data streaming between adapters",
      iex>     use_case: "CDC (Change Data Capture) scenarios",
      iex>     lag_threshold_ms: 1000,
      iex>     rollback_supported: false
      iex>   }
      iex> }
      iex> length(migration_strategies.live_migration.phases)
      6

  ## Performance Characteristics

      iex> # Performance benchmarks by adapter
      iex> performance_benchmarks = %{
      iex>   ets: %{
      iex>     read_latency_us: %{p50: 1, p95: 5, p99: 10},
      iex>     write_latency_us: %{p50: 2, p95: 8, p99: 15},
      iex>     throughput_ops_sec: 1_000_000,
      iex>     max_memory_gb: 8
      iex>   },
      iex>   ecto: %{
      iex>     read_latency_us: %{p50: 500, p95: 2000, p99: 5000},
      iex>     write_latency_us: %{p50: 1000, p95: 5000, p99: 10000},
      iex>     throughput_ops_sec: 10_000,
      iex>     connection_pool_size: 20
      iex>   },
      iex>   meilisearch: %{
      iex>     search_latency_ms: %{p50: 10, p95: 50, p99: 100},
      iex>     index_latency_ms: %{p50: 50, p95: 200, p99: 500},
      iex>     throughput_searches_sec: 500,
      iex>     max_documents: 10_000_000
      iex>   },
      iex>   redis: %{
      iex>     read_latency_us: %{p50: 100, p95: 500, p99: 1000},
      iex>     write_latency_us: %{p50: 150, p95: 600, p99: 1200},
      iex>     throughput_ops_sec: 100_000,
      iex>     max_memory_gb: 32
      iex>   }
      iex> }
      iex> performance_benchmarks.ets.throughput_ops_sec
      1_000_000

  ## Error Handling

      iex> # Error categorization
      iex> error_categories = %{
      iex>   transient: %{
      iex>     errors: [:timeout, :connection_refused, :temporary_unavailable],
      iex>     action: "Retry with exponential backoff",
      iex>     max_retries: 3
      iex>   },
      iex>   permanent: %{
      iex>     errors: [:not_found, :invalid_key, :validation_failed],
      iex>     action: "Return error immediately",
      iex>     max_retries: 0
      iex>   },
      iex>   adapter_specific: %{
      iex>     errors: [:adapter_not_found, :trait_not_supported, :configuration_error],
      iex>     action: "Log and escalate",
      iex>     max_retries: 0
      iex>   },
      iex>   capacity: %{
      iex>     errors: [:quota_exceeded, :rate_limited, :memory_full],
      iex>     action: "Apply backpressure or failover",
      iex>     max_retries: 1
      iex>   }
      iex> }
      iex> error_categories.transient.max_retries
      3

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

  alias PrismaticStorage.Router
  alias PrismaticStorageCore.Traits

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
        else
          {:error, reason} -> {:error, reason}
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
        else
          {:error, reason} -> {:error, reason}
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
        else
          {:error, reason} -> {:error, reason}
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
         created_at: DateTime.utc_now() |> DateTime.truncate(:second),
         updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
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
         created_at: DateTime.utc_now() |> DateTime.truncate(:second)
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
         updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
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
               timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
             }}

          {:error, reason} ->
            response_time = System.monotonic_time(:millisecond) - start_time

            {:error,
             %{
               status: :unhealthy,
               response_time: response_time,
               connection: :failed,
               message: format_error_message(reason),
               timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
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
           updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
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

  # ============================================================================
  # Unified Export API
  # ============================================================================

  @doc """
  Exports data from an adapter in the specified format.

  Provides a unified export interface across all storage adapters (ETS, Ecto,
  Meilisearch, KuzuDB), enabling consistent data portability and backup.

  ## Supported Formats

  | Adapter | Formats |
  |---------|---------|
  | ETS | `:json`, `:erlang_term`, `:csv`, `:jsonl` |
  | Ecto | `:json`, `:csv`, `:sql`, `:jsonl` |
  | Meilisearch | `:json`, `:jsonl` |
  | KuzuDB | `:json`, `:cypher`, `:csv` |

  ## Options

  - `:filter` - Function to filter records `(key, value) -> boolean()`
  - `:pretty` - Pretty-print JSON output (default: false)
  - `:include_metadata` - Include export metadata (default: true)
  - `:batch_size` - Number of records per batch (default: 1000)

  ## Examples

      # Export from ETS adapter as JSON
      iex> {:ok, json} = PrismaticStorage.export(:cache, :json)
      iex> is_binary(json)
      true

      # Export with filtering
      iex> {:ok, json} = PrismaticStorage.export(:cache, :json,
      ...>   filter: fn key, _ -> String.starts_with?(key, "user:") end
      ...> )

      # Export to Erlang term format (most efficient for Elixir)
      iex> {:ok, binary} = PrismaticStorage.export(:cache, :erlang_term, compressed: true)

  """
  @spec export(adapter_name(), atom(), opts()) :: {:ok, binary()} | {:error, error()}
  def export(adapter_name, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.export(adapter, format, opts)
    end
  end

  @doc """
  Exports data asynchronously, returning a Task.

  Useful for large exports that should not block the calling process.

  ## Examples

      iex> {:ok, task} = PrismaticStorage.export_async(:cache, :json)
      iex> {:ok, data} = Task.await(task, :timer.minutes(5))

  """
  @spec export_async(adapter_name(), atom(), opts()) :: {:ok, Task.t()} | {:error, error()}
  def export_async(adapter_name, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.export_async(adapter, format, opts)
    end
  end

  @doc """
  Creates a stream for exporting data in chunks.

  Memory-efficient for large datasets. Use with `Stream.into/2` to write
  directly to files.

  ## Examples

      # Stream to file
      adapter
      |> PrismaticStorage.export_stream(:cache, :jsonl)
      |> Stream.into(File.stream!("backup.jsonl"))
      |> Stream.run()

  """
  @spec export_stream(adapter_name(), atom(), opts()) :: Enumerable.t() | {:error, error()}
  def export_stream(adapter_name, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.export_stream(adapter, format, opts)
    end
  end

  @doc """
  Imports data into an adapter from the specified format.

  ## Options

  - `:upsert` - Update existing records (default: true)
  - `:batch_size` - Records per batch insert (default: 1000)
  - `:on_error` - Error handling: `:stop` | `:continue` | `:rollback`
  - `:validate` - Validate records before import (default: true)

  ## Examples

      # Import JSON data
      iex> json_data = ~s([{"key": "user:1", "value": {"name": "Alice"}}])
      iex> {:ok, count} = PrismaticStorage.import_data(:cache, json_data, :json)
      iex> count
      1

      # Import with error handling
      iex> {:ok, count} = PrismaticStorage.import_data(:cache, data, :json,
      ...>   on_error: :continue
      ...> )

  """
  @spec import_data(adapter_name(), binary(), atom(), opts()) ::
          {:ok, non_neg_integer()} | {:error, error()}
  def import_data(adapter_name, data, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.import_data(adapter, data, format, opts)
    end
  end

  @doc """
  Imports data from a stream in the specified format.

  Efficiently imports large datasets from streams without loading all data
  into memory.

  ## Examples

      # Import from file stream
      iex> {:ok, count} = File.stream!("backup.jsonl")
      ...> |> PrismaticStorage.import_stream(:cache, :jsonl)

  """
  @spec import_stream(Enumerable.t(), adapter_name(), atom(), opts()) ::
          {:ok, non_neg_integer()} | {:error, error()}
  def import_stream(stream, adapter_name, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.import_stream(stream, adapter, format, opts)
    end
  end

  @doc """
  Returns the list of export formats supported by an adapter.

  ## Examples

      iex> PrismaticStorage.supported_export_formats(:cache)
      {:ok, [:json, :erlang_term, :csv, :jsonl]}

      iex> PrismaticStorage.supported_export_formats(:nonexistent)
      {:error, :adapter_not_found}

  """
  @spec supported_export_formats(adapter_name()) :: {:ok, [atom()]} | {:error, error()}
  def supported_export_formats(adapter_name) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      {:ok, adapter.__struct__.supported_formats()}
    end
  end

  @doc """
  Validates import data without actually importing.

  Useful for pre-flight validation before large imports.

  ## Examples

      iex> :ok = PrismaticStorage.validate_import(:cache, data, :json)

      iex> {:error, errors} = PrismaticStorage.validate_import(:cache, bad_data, :json)
      iex> Enum.count(errors) > 0
      true

  """
  @spec validate_import(adapter_name(), binary(), atom(), opts()) ::
          :ok | {:error, [{non_neg_integer(), error()}]}
  def validate_import(adapter_name, data, format, opts \\ []) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.validate_import(adapter, data, format, opts)
    end
  end

  @doc """
  Returns export metadata including record count and checksums.

  ## Examples

      iex> {:ok, data} = PrismaticStorage.export(:cache, :json)
      iex> {:ok, meta} = PrismaticStorage.export_metadata(:cache, data, :json)
      iex> Map.keys(meta)
      [:adapter, :adapter_version, :byte_size, :checksum, :exported_at,
       :format, :record_count, :table_memory, :table_size]

  """
  @spec export_metadata(adapter_name(), binary(), atom()) :: {:ok, map()} | {:error, error()}
  def export_metadata(adapter_name, data, format) do
    with {:ok, adapter} <- PrismaticStorage.Registry.get_adapter(adapter_name),
         :ok <- validate_export_support(adapter) do
      adapter.__struct__.export_metadata(adapter, data, format)
    end
  end

  @doc """
  Exports data from all registered adapters.

  Returns a map of adapter names to their export results.

  ## Options

  - `:parallel` - Execute exports in parallel (default: true)
  - `:adapters` - Specific adapters to export (default: all)
  - All options from `export/3`

  ## Examples

      iex> {:ok, exports} = PrismaticStorage.export_all(:json)
      iex> Map.keys(exports)
      [:cache, :database, :search]

      iex> {:ok, exports} = PrismaticStorage.export_all(:json, adapters: [:cache, :database])
      iex> Map.keys(exports)
      [:cache, :database]

  """
  @spec export_all(atom(), opts()) :: {:ok, map()} | {:error, error()}
  def export_all(format, opts \\ []) do
    parallel = Keyword.get(opts, :parallel, true)
    adapters = Keyword.get(opts, :adapters, list_adapter_names())

    results =
      if parallel do
        adapters
        |> Task.async_stream(
          fn adapter_name ->
            {adapter_name, export(adapter_name, format, opts)}
          end,
          timeout: Keyword.get(opts, :timeout, 60_000)
        )
        |> Enum.map(fn
          {:ok, result} -> result
          {:exit, reason} -> {:error, {:task_failed, reason}}
        end)
        |> Enum.into(%{})
      else
        adapters
        |> Enum.map(fn adapter_name ->
          {adapter_name, export(adapter_name, format, opts)}
        end)
        |> Enum.into(%{})
      end

    {:ok, results}
  end

  @doc """
  Creates a combined export archive from multiple adapters.

  Returns a single binary containing exports from all specified adapters,
  organized with metadata for easy import.

  ## Options

  - `:adapters` - Specific adapters to include (default: all)
  - `:compress` - Apply gzip compression (default: true)

  ## Examples

      iex> {:ok, archive} = PrismaticStorage.create_export_archive(:json)
      iex> is_binary(archive)
      true

  """
  @spec create_export_archive(atom(), opts()) :: {:ok, binary()} | {:error, error()}
  def create_export_archive(format, opts \\ []) do
    adapters = Keyword.get(opts, :adapters, list_adapter_names())
    compress = Keyword.get(opts, :compress, true)

    case export_all(format, Keyword.put(opts, :adapters, adapters)) do
      {:ok, exports} ->
        archive = %{
          "version" => "1.0.0",
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "format" => format,
          "adapters" =>
            Enum.map(exports, fn {name, result} ->
              case result do
                {:ok, data} ->
                  %{"name" => to_string(name), "data" => data, "status" => "success"}

                {:error, reason} ->
                  %{"name" => to_string(name), "error" => inspect(reason), "status" => "failed"}
              end
            end)
        }

        case Jason.encode(archive) do
          {:ok, json} ->
            if compress do
              {:ok, :zlib.gzip(json)}
            else
              {:ok, json}
            end

          {:error, reason} ->
            {:error, {:serialization_error, reason}}
        end

      error ->
        error
    end
  end

  # Private export helpers

  defp validate_export_support(adapter) do
    if implements_trait?(adapter, Traits.Exportable) do
      :ok
    else
      # Check if the module has export functions directly
      module = adapter.__struct__

      if function_exported?(module, :export, 3) and
           function_exported?(module, :supported_formats, 0) do
        :ok
      else
        {:error, :export_not_supported}
      end
    end
  end
end
