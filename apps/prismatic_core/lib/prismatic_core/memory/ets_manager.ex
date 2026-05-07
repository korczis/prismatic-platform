defmodule PrismaticCore.Memory.EtsManager do
  @moduledoc """
  Comprehensive ETS memory management system for the Prismatic Platform.

  Provides centralized management of all ETS tables across the platform with:
  - **Size Limits**: Configurable maximum entries per table
  - **TTL Policies**: Time-to-live expiration for cached data
  - **LRU Eviction**: Least-recently-used eviction when limits are reached
  - **Memory Monitoring**: Real-time memory pressure detection and alerts
  - **Telemetry Integration**: Comprehensive metrics for monitoring
  - **Zero Downtime Migration**: Graceful migration of existing tables

  ## Features

  - **Table Registration**: Centralized registry of all managed ETS tables
  - **Size Management**: Per-table size limits with automatic eviction
  - **TTL Management**: Configurable expiration policies
  - **LRU Tracking**: Access-time based eviction for optimal cache performance
  - **Memory Pressure Detection**: System-wide memory monitoring with alerts
  - **Telemetry Events**: Detailed metrics for monitoring and alerting
  - **Configuration**: Runtime-configurable limits and policies
  - **Migration Support**: Seamless migration of existing ETS tables

  ## Configuration

      config :prismatic_core, PrismaticCore.Memory.EtsManager,
        # Global defaults
        default_max_size: 50_000,
        default_ttl_seconds: 3600,
        memory_check_interval_ms: 30_000,
        memory_pressure_threshold: 0.85,
        cleanup_batch_size: 1000,

        # Per-table overrides
        table_configs: %{
          prismatic_api_l2_cache: %{max_size: 100_000, ttl_seconds: 7200},
          academy_topics: %{max_size: 10_000, ttl_seconds: 86400},
          prismatic_api_registry: %{max_size: 50_000, ttl_seconds: 3600},
          dd_sources: %{max_size: 1000, ttl_seconds: 86400}
        }

  ## Usage

      # Register a new managed table
      EtsManager.register_table(:my_table, %{
        max_size: 10_000,
        ttl_seconds: 3600,
        lru_enabled: true,
        owner: self()
      })

      # Create a managed table
      table = EtsManager.create_managed_table(:my_cache, [
        :set, :public, :named_table,
        read_concurrency: true
      ])

      # Insert with automatic LRU tracking
      EtsManager.managed_insert(:my_table, {"key", "value"})

      # Lookup with LRU update
      result = EtsManager.managed_lookup(:my_table, "key")

      # Force cleanup of expired entries
      EtsManager.cleanup_expired(:my_table)

      # Get memory stats
      stats = EtsManager.memory_stats()

  ## Telemetry Events

  - `[:prismatic_core, :memory, :ets_manager, :table_registered]`
  - `[:prismatic_core, :memory, :ets_manager, :size_limit_exceeded]`
  - `[:prismatic_core, :memory, :ets_manager, :ttl_cleanup]`
  - `[:prismatic_core, :memory, :ets_manager, :lru_eviction]`
  - `[:prismatic_core, :memory, :ets_manager, :memory_pressure]`
  - `[:prismatic_core, :memory, :ets_manager, :memory_stats]`
  """

  use GenServer
  require Logger

  alias PrismaticCore.Memory.EtsTable

  @registry_table :ets_manager_registry
  @lru_table :ets_manager_lru

  @type table_config :: %{
    max_size: non_neg_integer(),
    ttl_seconds: non_neg_integer(),
    lru_enabled: boolean(),
    owner: pid() | atom(),
    table_type: :set | :ordered_set | :bag | :duplicate_bag,
    created_at: DateTime.t(),
    last_cleanup: DateTime.t()
  }

  @type memory_stats :: %{
    total_tables: non_neg_integer(),
    total_memory_bytes: non_neg_integer(),
    memory_pressure: float(),
    largest_tables: [table_info()],
    expired_entries: non_neg_integer(),
    evicted_entries: non_neg_integer()
  }

  @type table_info :: %{
    name: atom(),
    size: non_neg_integer(),
    memory_bytes: non_neg_integer(),
    config: table_config()
  }

  ## Public API

  @doc """
  Start the ETS Manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an existing ETS table for management.

  This allows gradual migration of existing tables to the managed system.
  """
  @spec register_table(atom(), table_config()) :: :ok | {:error, term()}
  def register_table(table_name, config) when is_atom(table_name) and is_map(config) do
    GenServer.call(__MODULE__, {:register_table, table_name, config}, 5_000)
  end

  @doc """
  Create a new managed ETS table with automatic memory management.
  """
  @spec create_managed_table(atom(), [term()], table_config()) :: atom() | {:error, term()}
  def create_managed_table(table_name, ets_opts, config \\ %{}) do
    GenServer.call(__MODULE__, {:create_managed_table, table_name, ets_opts, config}, 5_000)
  end

  @doc """
  Insert into a managed table with LRU tracking and size limit enforcement.
  """
  @spec managed_insert(atom(), tuple() | [tuple()]) :: true | {:error, term()}
  def managed_insert(table_name, object_or_objects) do
    case get_table_config(table_name) do
      {:ok, config} ->
        insert_with_management(table_name, object_or_objects, config)

      {:error, :not_managed} ->
        # Fallback to regular ETS insert for unmanaged tables
        :ets.insert(table_name, object_or_objects)

      error ->
        error
    end
  end

  @doc """
  Lookup in a managed table with LRU tracking.
  """
  @spec managed_lookup(atom(), term()) :: [tuple()] | {:error, term()}
  def managed_lookup(table_name, key) do
    case get_table_config(table_name) do
      {:ok, config} ->
        result = :ets.lookup(table_name, key)

        # Update LRU if enabled and key found
        if config.lru_enabled and result != [] do
          update_lru_access(table_name, key)
        end

        result

      {:error, :not_managed} ->
        # Fallback to regular ETS lookup for unmanaged tables
        :ets.lookup(table_name, key)

      error ->
        error
    end
  end

  @doc """
  Delete from a managed table with LRU cleanup.
  """
  @spec managed_delete(atom(), term()) :: true | {:error, term()}
  def managed_delete(table_name, key) do
    case get_table_config(table_name) do
      {:ok, config} ->
        result = :ets.delete(table_name, key)

        # Remove from LRU tracking if enabled
        if config.lru_enabled do
          remove_lru_entry(table_name, key)
        end

        result

      {:error, :not_managed} ->
        # Fallback to regular ETS delete for unmanaged tables
        :ets.delete(table_name, key)

      error ->
        error
    end
  end

  @doc """
  Force cleanup of expired entries in a managed table.
  """
  @spec cleanup_expired(atom()) :: {:ok, non_neg_integer()} | {:error, term()}
  def cleanup_expired(table_name) do
    GenServer.call(__MODULE__, {:cleanup_expired, table_name}, 5_000)
  end

  @doc """
  Force LRU eviction when size limit is exceeded.
  """
  @spec enforce_size_limit(atom()) :: {:ok, non_neg_integer()} | {:error, term()}
  def enforce_size_limit(table_name) do
    GenServer.call(__MODULE__, {:enforce_size_limit, table_name}, 5_000)
  end

  @doc """
  Get comprehensive memory statistics for all managed tables.
  """
  @spec memory_stats() :: memory_stats()
  def memory_stats do
    GenServer.call(__MODULE__, :memory_stats, 5_000)
  end

  @doc """
  Get configuration for a specific table.
  """
  @spec get_table_config(atom()) :: {:ok, table_config()} | {:error, :not_managed | term()}
  def get_table_config(table_name) do
    case :ets.lookup(@registry_table, table_name) do
      [{^table_name, config}] ->
        {:ok, config}

      [] ->
        {:error, :not_managed}
    end
  rescue
    ArgumentError ->
      {:error, :registry_not_available}
  end

  @doc """
  List all registered managed tables.
  """
  @spec list_managed_tables() :: [table_info()]
  def list_managed_tables do
    GenServer.call(__MODULE__, :list_managed_tables, 5_000)
  end

  @doc """
  Migrate an existing ETS table to managed status.

  This preserves all existing data while adding management features.
  """
  @spec migrate_table(atom(), table_config()) :: :ok | {:error, term()}
  def migrate_table(table_name, config) do
    GenServer.call(__MODULE__, {:migrate_table, table_name, config}, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Create management tables
    registry_table = create_registry_table()
    lru_table = create_lru_table()

    # Start memory monitoring
    schedule_memory_check()

    # Load configuration
    config = load_configuration(opts)

    state = %{
      registry_table: registry_table,
      lru_table: lru_table,
      config: config,
      stats: %{
        tables_registered: 0,
        total_cleanups: 0,
        total_evictions: 0,
        memory_alerts: 0
      }
    }

    Logger.info("[EtsManager] Started with configuration: #{inspect(config.defaults)}")

    # Auto-discover and register existing critical tables
    schedule_auto_discovery()

    {:ok, state}
  end

  @impl true
  def handle_call({:register_table, table_name, config}, _from, state) do
    case validate_table_exists(table_name) do
      :ok ->
        full_config = build_table_config(config, state.config.defaults)
        register_table_internal(table_name, full_config)

        emit_telemetry(:table_registered, %{count: 1}, %{
          table: table_name,
          config: full_config
        })

        new_stats = Map.update!(state.stats, :tables_registered, &(&1 + 1))
        {:reply, :ok, %{state | stats: new_stats}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:create_managed_table, table_name, ets_opts, config}, _from, state) do
    case create_table_with_management(table_name, ets_opts, config, state.config.defaults) do
      {:ok, table} ->
        emit_telemetry(:table_created, %{count: 1}, %{
          table: table_name,
          config: config
        })

        new_stats = Map.update!(state.stats, :tables_registered, &(&1 + 1))
        {:reply, table, %{state | stats: new_stats}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:cleanup_expired, table_name}, _from, state) do
    case cleanup_expired_entries(table_name) do
      {:ok, count} ->
        emit_telemetry(:ttl_cleanup, %{expired_count: count}, %{
          table: table_name
        })

        new_stats = Map.update!(state.stats, :total_cleanups, &(&1 + 1))
        {:reply, {:ok, count}, %{state | stats: new_stats}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:enforce_size_limit, table_name}, _from, state) do
    case enforce_table_size_limit(table_name) do
      {:ok, evicted_count} ->
        emit_telemetry(:lru_eviction, %{evicted_count: evicted_count}, %{
          table: table_name
        })

        new_stats = Map.update!(state.stats, :total_evictions, &(&1 + evicted_count))
        {:reply, {:ok, evicted_count}, %{state | stats: new_stats}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:memory_stats, _from, state) do
    stats = calculate_memory_stats(state)

    emit_telemetry(:memory_stats, %{
      total_tables: stats.total_tables,
      total_memory_bytes: stats.total_memory_bytes,
      memory_pressure: stats.memory_pressure
    }, %{
      largest_tables: stats.largest_tables
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:list_managed_tables, _from, state) do
    tables = list_tables_internal()
    {:reply, tables, state}
  end

  @impl true
  def handle_call({:migrate_table, table_name, config}, _from, state) do
    case migrate_table_internal(table_name, config, state.config.defaults) do
      :ok ->
        emit_telemetry(:table_migrated, %{count: 1}, %{
          table: table_name,
          config: config
        })

        new_stats = Map.update!(state.stats, :tables_registered, &(&1 + 1))
        {:reply, :ok, %{state | stats: new_stats}}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_info(:memory_check, state) do
    perform_memory_check(state)
    schedule_memory_check()
    {:noreply, state}
  end

  @impl true
  def handle_info(:auto_discovery, state) do
    perform_auto_discovery(state.config.defaults)
    {:noreply, state}
  end

  @impl true
  def handle_info({:cleanup_table, table_name}, state) do
    case cleanup_expired_entries(table_name) do
      {:ok, count} when count > 0 ->
        Logger.debug("[EtsManager] Cleaned #{count} expired entries from #{table_name}")

      _ ->
        :ok
    end

    {:noreply, state}
  end

  ## Private Functions

  defp create_registry_table do
    :ets.new(@registry_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])
  end

  defp create_lru_table do
    :ets.new(@lru_table, [
      :ordered_set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])
  end

  defp load_configuration(opts) do
    app_config = Application.get_env(:prismatic_core, __MODULE__, [])

    defaults = %{
      max_size: Keyword.get(app_config, :default_max_size, 50_000),
      ttl_seconds: Keyword.get(app_config, :default_ttl_seconds, 3600),
      lru_enabled: true,
      memory_check_interval_ms: Keyword.get(app_config, :memory_check_interval_ms, 30_000),
      memory_pressure_threshold: Keyword.get(app_config, :memory_pressure_threshold, 0.85),
      cleanup_batch_size: Keyword.get(app_config, :cleanup_batch_size, 1000)
    }

    table_configs = Keyword.get(app_config, :table_configs, %{})

    %{
      defaults: Map.merge(defaults, Enum.into(opts, %{})),
      table_configs: table_configs
    }
  end

  defp validate_table_exists(table_name) do
    case :ets.whereis(table_name) do
      :undefined ->
        {:error, :table_not_found}

      _ref ->
        :ok
    end
  rescue
    _ ->
      {:error, :table_access_error}
  end

  defp build_table_config(config, defaults) do
    base_config = %{
      max_size: Map.get(config, :max_size, defaults.max_size),
      ttl_seconds: Map.get(config, :ttl_seconds, defaults.ttl_seconds),
      lru_enabled: Map.get(config, :lru_enabled, defaults.lru_enabled),
      owner: Map.get(config, :owner, self()),
      table_type: Map.get(config, :table_type, :set),
      created_at: DateTime.utc_now(),
      last_cleanup: DateTime.utc_now()
    }

    struct(EtsTable.Config, base_config)
  end

  defp register_table_internal(table_name, config) do
    :ets.insert(@registry_table, {table_name, config})

    # Schedule periodic cleanup if TTL is enabled
    if config.ttl_seconds > 0 do
      schedule_table_cleanup(table_name, config.ttl_seconds)
    end

    :ok
  end

  defp create_table_with_management(table_name, ets_opts, config, defaults) do
    try do
      table = :ets.new(table_name, ets_opts)
      full_config = build_table_config(config, defaults)
      register_table_internal(table_name, full_config)

      {:ok, table}
    rescue
      e ->
        {:error, e}
    end
  end

  defp insert_with_management(table_name, object_or_objects, config) do
    try do
      # Check size limit before insert
      current_size = :ets.info(table_name, :size)
      objects = if is_list(object_or_objects), do: object_or_objects, else: [object_or_objects]

      if current_size + length(objects) > config.max_size do
        # Trigger LRU eviction
        case enforce_table_size_limit(table_name) do
          {:ok, _evicted_count} ->
            perform_insert_with_lru(table_name, object_or_objects, config)

          error ->
            error
        end
      else
        perform_insert_with_lru(table_name, object_or_objects, config)
      end
    rescue
      e ->
        {:error, e}
    end
  end

  defp perform_insert_with_lru(table_name, object_or_objects, config) do
    result = :ets.insert(table_name, object_or_objects)

    # Update LRU tracking if enabled
    if config.lru_enabled do
      objects = if is_list(object_or_objects), do: object_or_objects, else: [object_or_objects]

      Enum.each(objects, fn obj ->
        key = elem(obj, 0)
        update_lru_access(table_name, key)
      end)
    end

    result
  end

  defp update_lru_access(table_name, key) do
    timestamp = System.monotonic_time(:microsecond)
    :ets.insert(@lru_table, {{table_name, key}, timestamp})
  end

  defp remove_lru_entry(table_name, key) do
    :ets.delete(@lru_table, {table_name, key})
  end

  defp cleanup_expired_entries(table_name) do
    case get_table_config(table_name) do
      {:ok, config} when config.ttl_seconds > 0 ->
        perform_ttl_cleanup(table_name, config)

      {:ok, _config} ->
        {:ok, 0}

      error ->
        error
    end
  end

  defp perform_ttl_cleanup(table_name, config) do
    try do
      cutoff_time = System.monotonic_time(:microsecond) - (config.ttl_seconds * 1_000_000)

      # Find expired LRU entries
      expired_keys =
        :ets.select(@lru_table, [
          {{{table_name, :"$1"}, :"$2"}, [{:<, :"$2", cutoff_time}], [:"$1"]}
        ])

      # Delete expired entries
      Enum.each(expired_keys, fn key ->
        :ets.delete(table_name, key)
        :ets.delete(@lru_table, {table_name, key})
      end)

      # Update last cleanup time
      update_table_config(table_name, %{last_cleanup: DateTime.utc_now()})

      {:ok, length(expired_keys)}
    rescue
      e ->
        Logger.error("[EtsManager] TTL cleanup failed for #{table_name}: #{inspect(e)}")
        {:error, e}
    end
  end

  defp enforce_table_size_limit(table_name) do
    case get_table_config(table_name) do
      {:ok, config} ->
        current_size = :ets.info(table_name, :size)

        if current_size > config.max_size do
          evict_count = current_size - config.max_size + div(config.max_size, 10)  # Evict 10% extra
          perform_lru_eviction(table_name, evict_count)
        else
          {:ok, 0}
        end

      error ->
        error
    end
  end

  defp perform_lru_eviction(table_name, evict_count) do
    try do
      # Get oldest entries for this table
      oldest_entries =
        :ets.select(@lru_table, [
          {{{table_name, :"$1"}, :"$2"}, [], [{{:"$1", :"$2"}}]}
        ])
        |> Enum.sort_by(fn {_key, timestamp} -> timestamp end)
        |> Enum.take(evict_count)

      # Evict the oldest entries
      Enum.each(oldest_entries, fn {key, _timestamp} ->
        :ets.delete(table_name, key)
        :ets.delete(@lru_table, {table_name, key})
      end)

      {:ok, length(oldest_entries)}
    rescue
      e ->
        Logger.error("[EtsManager] LRU eviction failed for #{table_name}: #{inspect(e)}")
        {:error, e}
    end
  end

  defp calculate_memory_stats(state) do
    tables = list_tables_internal()

    total_ets_memory =
      tables
      |> Enum.map(& &1.memory_bytes)
      |> Enum.sum()

    # Calculate memory pressure directly using BEAM memory info
    total_system_memory = :erlang.memory(:total)
    process_memory = :erlang.memory(:processes)
    memory_pressure = (process_memory / total_system_memory) * 100.0

    largest_tables =
      tables
      |> Enum.sort_by(& &1.memory_bytes, :desc)
      |> Enum.take(10)

    %{
      total_tables: length(tables),
      total_memory_bytes: total_ets_memory,
      memory_pressure: memory_pressure,
      largest_tables: largest_tables,
      expired_entries: count_expired_entries(),
      evicted_entries: state.stats.total_evictions
    }
  end

  defp list_tables_internal do
    :ets.tab2list(@registry_table)
    |> Enum.map(fn {table_name, config} ->
      table_size = safe_ets_info(table_name, :size, 0)
      table_memory = safe_ets_info(table_name, :memory, 0) * :erlang.system_info(:wordsize)

      %{
        name: table_name,
        size: table_size,
        memory_bytes: table_memory,
        config: config
      }
    end)
  end

  defp safe_ets_info(table_name, key, default) do
    case :ets.info(table_name, key) do
      :undefined -> default
      value when is_integer(value) -> value
      _ -> default
    end
  rescue
    _ -> default
  end

  defp count_expired_entries do
    # This could be expensive for large tables, so we sample
    :ets.info(@lru_table, :size)
  end

  defp update_table_config(table_name, updates) do
    case :ets.lookup(@registry_table, table_name) do
      [{^table_name, config}] ->
        updated_config = Map.merge(config, updates)
        :ets.insert(@registry_table, {table_name, updated_config})

      [] ->
        :error
    end
  end

  defp schedule_memory_check do
    interval = Application.get_env(:prismatic_core, __MODULE__, [])
                |> Keyword.get(:memory_check_interval_ms, 30_000)

    Process.send_after(self(), :memory_check, interval)
  end

  defp schedule_auto_discovery do
    Process.send_after(self(), :auto_discovery, 5_000)  # 5 seconds after startup
  end

  defp schedule_table_cleanup(table_name, ttl_seconds) do
    # Schedule cleanup at TTL interval
    interval_ms = min(ttl_seconds * 1000, 3_600_000)  # Max 1 hour
    Process.send_after(self(), {:cleanup_table, table_name}, interval_ms)
  end

  defp perform_memory_check(state) do
    memory_stats = calculate_memory_stats(state)
    threshold = state.config.defaults.memory_pressure_threshold

    if memory_stats.memory_pressure > threshold do
      Logger.warning("[EtsManager] High memory pressure: #{Float.round(memory_stats.memory_pressure * 100, 1)}%")

      emit_telemetry(:memory_pressure, %{
        memory_pressure: memory_stats.memory_pressure,
        threshold: threshold
      }, %{
        largest_tables: memory_stats.largest_tables
      })

      # Trigger aggressive cleanup on largest tables
      trigger_emergency_cleanup(memory_stats.largest_tables)
    end
  end

  defp trigger_emergency_cleanup(largest_tables) do
    Enum.take(largest_tables, 5)  # Top 5 largest tables
    |> Enum.each(fn table_info ->
      Task.start(fn ->
        case cleanup_expired_entries(table_info.name) do
          {:ok, count} when count > 0 ->
            Logger.info("[EtsManager] Emergency cleanup: removed #{count} entries from #{table_info.name}")

          _ ->
            # If no expired entries, force LRU eviction of 10%
            evict_count = div(table_info.size, 10)
            if evict_count > 0 do
              case perform_lru_eviction(table_info.name, evict_count) do
                {:ok, evicted} ->
                  Logger.info("[EtsManager] Emergency eviction: removed #{evicted} entries from #{table_info.name}")

                error ->
                  Logger.warning("[EtsManager] Emergency eviction failed for #{table_info.name}: #{inspect(error)}")
              end
            end
        end
      end)
    end)
  end

  defp perform_auto_discovery(defaults) do
    Logger.info("[EtsManager] Starting auto-discovery of critical ETS tables...")

    critical_tables = [
      {:prismatic_api_l2_cache, %{max_size: 100_000, ttl_seconds: 7200}},
      {:prismatic_api_l2_cache_meta, %{max_size: 100_000, ttl_seconds: 7200}},
      {:prismatic_api_registry, %{max_size: 50_000, ttl_seconds: 3600}},
      {:academy_topics, %{max_size: 10_000, ttl_seconds: 86_400}},
      {:academy_interconnections, %{max_size: 50_000, ttl_seconds: 86_400}},
      {:academy_search_index, %{max_size: 100_000, ttl_seconds: 86_400}},
      {:dd_sources, %{max_size: 1000, ttl_seconds: 86_400}},
      {:dd_source_groups, %{max_size: 1000, ttl_seconds: 86_400}}
    ]

    Enum.each(critical_tables, fn {table_name, config} ->
      case validate_table_exists(table_name) do
        :ok ->
          case get_table_config(table_name) do
            {:error, :not_managed} ->
              full_config = build_table_config(config, defaults)
              register_table_internal(table_name, full_config)
              Logger.info("[EtsManager] Auto-registered critical table: #{table_name}")

            {:ok, _existing_config} ->
              # Already managed
              :ok

            _error ->
              :ok
          end

        {:error, :table_not_found} ->
          # Table doesn't exist yet, skip
          :ok

        _error ->
          :ok
      end
    end)

    Logger.info("[EtsManager] Auto-discovery completed")
  end

  defp migrate_table_internal(table_name, config, defaults) do
    case validate_table_exists(table_name) do
      :ok ->
        full_config = build_table_config(config, defaults)
        register_table_internal(table_name, full_config)

        # If LRU is enabled, build initial LRU index
        if full_config.lru_enabled do
          build_initial_lru_index(table_name)
        end

        :ok

      error ->
        error
    end
  end

  defp build_initial_lru_index(table_name) do
    # For existing table data, set current time as access time for all keys
    current_time = System.monotonic_time(:microsecond)

    try do
      # Get all keys from the table
      keys = :ets.select(table_name, [{{:"$1", :_}, [], [:"$1"]}])

      # Insert LRU entries with current timestamp
      Enum.each(keys, fn key ->
        :ets.insert(@lru_table, {{table_name, key}, current_time})
      end)

      Logger.info("[EtsManager] Built initial LRU index for #{table_name} with #{length(keys)} entries")
    rescue
      e ->
        Logger.warning("[EtsManager] Failed to build LRU index for #{table_name}: #{inspect(e)}")
    end
  end

  defp emit_telemetry(event_suffix, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_core, :memory, :ets_manager, event_suffix],
      measurements,
      metadata
    )
  end
end
