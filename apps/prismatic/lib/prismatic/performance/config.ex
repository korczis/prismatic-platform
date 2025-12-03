defmodule Prismatic.Performance.Config do
  @moduledoc """
  Centralized performance configuration and dynamic tuning for the Prismatic Platform.

  Provides runtime-configurable performance parameters with automatic optimization
  based on system metrics and load patterns.

  ## Architecture

  This module serves as the single source of truth for all performance-related
  configuration across the platform:

  - Query optimization parameters
  - Connection pool sizing
  - Cache configuration
  - Batch processing limits
  - Circuit breaker thresholds
  - Memory limits and monitoring

  ## Usage

      # Get specific configuration
      threshold = Prismatic.Performance.Config.get(:slow_query_threshold_ms)

      # Get all configuration
      config = Prismatic.Performance.Config.all()

      # Update configuration at runtime
      :ok = Prismatic.Performance.Config.update(:slow_query_threshold_ms, 100)

      # Reset to defaults
      :ok = Prismatic.Performance.Config.reset()

      # Get configuration for specific domain
      query_config = Prismatic.Performance.Config.domain(:query)
      cache_config = Prismatic.Performance.Config.domain(:cache)

  ## Configuration Domains

  - `:query` - Query performance settings
  - `:cache` - Caching configuration
  - `:pool` - Connection pool settings
  - `:batch` - Batch processing limits
  - `:circuit_breaker` - Circuit breaker parameters
  - `:memory` - Memory management
  - `:monitoring` - Health monitoring

  ## Environment Variables

  Configuration can be overridden via environment variables:

      PRISMATIC_SLOW_QUERY_THRESHOLD_MS=100
      PRISMATIC_CACHE_TTL_MS=600000
      PRISMATIC_REDIS_POOL_SIZE=20

  ## Telemetry

  Configuration changes emit telemetry events:
  - `[:prismatic, :performance, :config, :update]`
  - `[:prismatic, :performance, :config, :reset]`
  """

  use GenServer

  require Logger

  @type config_key ::
          :slow_query_threshold_ms
          | :auto_explain_threshold_ms
          | :query_cache_ttl_ms
          | :query_cache_max_size
          | :redis_pool_size
          | :kuzudb_pool_size
          | :http_pool_size
          | :batch_max_concurrency
          | :batch_timeout_ms
          | :circuit_breaker_threshold
          | :circuit_breaker_timeout_ms
          | :cache_memory_limit_mb
          | :ets_table_limit
          | :metrics_window_ms
          | :health_check_interval_ms
          | :gc_pressure_threshold
          | :max_heap_size_mb

  @type config_domain ::
          :query | :cache | :pool | :batch | :circuit_breaker | :memory | :monitoring

  # Default configuration values
  @default_config %{
    # Query Performance
    slow_query_threshold_ms: 50,
    auto_explain_threshold_ms: 100,
    query_cache_ttl_ms: 300_000,
    query_cache_max_size: 10_000,
    query_timeout_ms: 30_000,
    prepared_statement_cache_size: 100,

    # Connection Pools
    redis_pool_size: 10,
    kuzudb_pool_size: 10,
    http_pool_size: 32,
    http_pool_count: 8,
    ecto_pool_size: 20,
    connection_timeout_ms: 5_000,

    # Batch Processing
    batch_max_concurrency: System.schedulers_online() * 2,
    batch_timeout_ms: 30_000,
    batch_chunk_size: 1_000,
    stream_buffer_size: 500,

    # Circuit Breaker
    circuit_breaker_threshold: 5,
    circuit_breaker_timeout_ms: 30_000,
    circuit_breaker_half_open_max: 3,

    # Memory Limits
    cache_memory_limit_mb: 512,
    ets_table_limit: 100_000,
    max_heap_size_mb: 2_048,
    gc_pressure_threshold: 0.7,

    # Monitoring
    metrics_window_ms: 600_000,
    health_check_interval_ms: 30_000,
    slow_query_log_limit: 100,
    telemetry_sample_rate: 1.0
  }

  # Domain mapping for configuration keys
  @domain_keys %{
    query: [
      :slow_query_threshold_ms,
      :auto_explain_threshold_ms,
      :query_cache_ttl_ms,
      :query_cache_max_size,
      :query_timeout_ms,
      :prepared_statement_cache_size
    ],
    cache: [
      :query_cache_ttl_ms,
      :query_cache_max_size,
      :cache_memory_limit_mb,
      :ets_table_limit
    ],
    pool: [
      :redis_pool_size,
      :kuzudb_pool_size,
      :http_pool_size,
      :http_pool_count,
      :ecto_pool_size,
      :connection_timeout_ms
    ],
    batch: [
      :batch_max_concurrency,
      :batch_timeout_ms,
      :batch_chunk_size,
      :stream_buffer_size
    ],
    circuit_breaker: [
      :circuit_breaker_threshold,
      :circuit_breaker_timeout_ms,
      :circuit_breaker_half_open_max
    ],
    memory: [
      :cache_memory_limit_mb,
      :ets_table_limit,
      :max_heap_size_mb,
      :gc_pressure_threshold
    ],
    monitoring: [
      :metrics_window_ms,
      :health_check_interval_ms,
      :slow_query_log_limit,
      :telemetry_sample_rate
    ]
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the performance configuration GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets a specific configuration value.

  ## Examples

      iex> Prismatic.Performance.Config.get(:slow_query_threshold_ms)
      50

      iex> Prismatic.Performance.Config.get(:nonexistent_key)
      nil
  """
  @spec get(config_key()) :: term() | nil
  def get(key) do
    GenServer.call(__MODULE__, {:get, key}, 30_000)
  end

  @doc """
  Gets a configuration value with a default fallback.

  ## Examples

      iex> Prismatic.Performance.Config.get(:slow_query_threshold_ms, 100)
      50

      iex> Prismatic.Performance.Config.get(:nonexistent_key, 42)
      42
  """
  @spec get(config_key(), term()) :: term()
  def get(key, default) do
    case get(key) do
      nil -> default
      value -> value
    end
  end

  @doc """
  Gets all configuration values.

  ## Examples

      iex> config = Prismatic.Performance.Config.all()
      iex> is_map(config)
      true
  """
  @spec all() :: map()
  def all do
    GenServer.call(__MODULE__, :all, 30_000)
  end

  @doc """
  Gets configuration for a specific domain.

  ## Domains

  - `:query` - Query performance settings
  - `:cache` - Caching configuration
  - `:pool` - Connection pool settings
  - `:batch` - Batch processing limits
  - `:circuit_breaker` - Circuit breaker parameters
  - `:memory` - Memory management
  - `:monitoring` - Health monitoring

  ## Examples

      iex> query_config = Prismatic.Performance.Config.domain(:query)
      iex> Map.has_key?(query_config, :slow_query_threshold_ms)
      true
  """
  @spec domain(config_domain()) :: map()
  def domain(domain) do
    GenServer.call(__MODULE__, {:domain, domain}, 30_000)
  end

  @doc """
  Updates a configuration value at runtime.

  Emits telemetry event: `[:prismatic, :performance, :config, :update]`

  ## Examples

      iex> :ok = Prismatic.Performance.Config.update(:slow_query_threshold_ms, 100)
      :ok
  """
  @spec update(config_key(), term()) :: :ok | {:error, :invalid_key}
  def update(key, value) do
    GenServer.call(__MODULE__, {:update, key, value}, 30_000)
  end

  @doc """
  Updates multiple configuration values at once.

  ## Examples

      iex> :ok = Prismatic.Performance.Config.update_many(%{
      ...>   slow_query_threshold_ms: 100,
      ...>   query_cache_ttl_ms: 600_000
      ...> })
      :ok
  """
  @spec update_many(map()) :: :ok
  def update_many(updates) when is_map(updates) do
    GenServer.call(__MODULE__, {:update_many, updates}, 30_000)
  end

  @doc """
  Resets all configuration to default values.

  Emits telemetry event: `[:prismatic, :performance, :config, :reset]`

  ## Examples

      iex> :ok = Prismatic.Performance.Config.reset()
      :ok
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  @doc """
  Returns default configuration values.

  ## Examples

      iex> defaults = Prismatic.Performance.Config.defaults()
      iex> defaults.slow_query_threshold_ms
      50
  """
  @spec defaults() :: map()
  def defaults do
    @default_config
  end

  @doc """
  Validates a configuration key and value.

  ## Examples

      iex> Prismatic.Performance.Config.validate(:slow_query_threshold_ms, 100)
      :ok

      iex> Prismatic.Performance.Config.validate(:slow_query_threshold_ms, -1)
      {:error, "slow_query_threshold_ms must be positive"}
  """
  @spec validate(config_key(), term()) :: :ok | {:error, String.t()}
  def validate(key, value) do
    case validate_value(key, value) do
      true -> :ok
      false -> {:error, validation_error_message(key, value)}
    end
  end

  @doc """
  Applies environment variable overrides to configuration.

  Environment variables follow the pattern: `PRISMATIC_<KEY>` where `<KEY>`
  is the uppercase, underscore-separated version of the config key.

  ## Examples

      # With PRISMATIC_SLOW_QUERY_THRESHOLD_MS=100 set
      iex> Prismatic.Performance.Config.apply_env_overrides()
      :ok
  """
  @spec apply_env_overrides() :: :ok
  def apply_env_overrides do
    GenServer.call(__MODULE__, :apply_env_overrides, 30_000)
  end

  @doc """
  Returns performance recommendations based on current system state.

  Analyzes system metrics and provides optimization suggestions.

  ## Examples

      iex> recommendations = Prismatic.Performance.Config.recommendations()
      iex> is_list(recommendations)
      true
  """
  @spec recommendations() :: [String.t()]
  def recommendations do
    GenServer.call(__MODULE__, :recommendations, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    # Start with defaults
    initial_config = @default_config

    # Apply any provided options
    config = Map.merge(initial_config, Map.new(opts))

    state = %{
      config: config,
      update_history: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[Performance.Config] Initialized with #{map_size(config)} parameters")

    {:ok, state, {:continue, :apply_env_overrides}}
  end

  @impl GenServer
  def handle_continue(:apply_env_overrides, state) do
    updated_config = apply_environment_overrides(state.config)

    if updated_config != state.config do
      Logger.info("[Performance.Config] Applied environment variable overrides")
    end

    {:noreply, %{state | config: updated_config}}
  end

  @impl GenServer
  def handle_call({:get, key}, _from, state) do
    value = Map.get(state.config, key)
    {:reply, value, state}
  end

  @impl GenServer
  def handle_call(:all, _from, state) do
    {:reply, state.config, state}
  end

  @impl GenServer
  def handle_call({:domain, domain}, _from, state) do
    keys = Map.get(@domain_keys, domain, [])
    domain_config = Map.take(state.config, keys)
    {:reply, domain_config, state}
  end

  @impl GenServer
  def handle_call({:update, key, value}, _from, state) do
    if Map.has_key?(@default_config, key) do
      case validate_value(key, value) do
        true ->
          old_value = Map.get(state.config, key)
          new_config = Map.put(state.config, key, value)

          # Record update in history
          update_record = %{
            key: key,
            old_value: old_value,
            new_value: value,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          new_history = [update_record | Enum.take(state.update_history, 99)]

          # Emit telemetry
          emit_update_telemetry(key, old_value, value)

          Logger.info("[Performance.Config] Updated #{key}: #{old_value} -> #{value}")

          {:reply, :ok, %{state | config: new_config, update_history: new_history}}

        false ->
          Logger.warning("[Performance.Config] Invalid value for #{key}: #{inspect(value)}")
          {:reply, {:error, :invalid_value}, state}
      end
    else
      {:reply, {:error, :invalid_key}, state}
    end
  end

  @impl GenServer
  def handle_call({:update_many, updates}, _from, state) do
    {valid_updates, _invalid} =
      Enum.split_with(updates, fn {key, value} ->
        Map.has_key?(@default_config, key) and validate_value(key, value)
      end)

    new_config = Map.merge(state.config, Map.new(valid_updates))

    Logger.info("[Performance.Config] Batch updated #{length(valid_updates)} parameters")

    {:reply, :ok, %{state | config: new_config}}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    emit_reset_telemetry()
    Logger.info("[Performance.Config] Reset to default configuration")
    {:reply, :ok, %{state | config: @default_config}}
  end

  @impl GenServer
  def handle_call(:apply_env_overrides, _from, state) do
    updated_config = apply_environment_overrides(state.config)
    {:reply, :ok, %{state | config: updated_config}}
  end

  @impl GenServer
  def handle_call(:recommendations, _from, state) do
    recs = generate_recommendations(state.config)
    {:reply, recs, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp apply_environment_overrides(config) do
    Enum.reduce(config, config, fn {key, _value}, acc ->
      env_key = "PRISMATIC_#{key |> Atom.to_string() |> String.upcase()}"

      case System.get_env(env_key) do
        nil ->
          acc

        env_value ->
          case parse_env_value(key, env_value) do
            {:ok, parsed_value} ->
              Logger.debug("[Performance.Config] Override from env: #{key} = #{env_value}")
              Map.put(acc, key, parsed_value)

            :error ->
              Logger.warning("[Performance.Config] Invalid env value for #{key}: #{env_value}")
              acc
          end
      end
    end)
  end

  defp parse_env_value(key, value) do
    # Determine type from default value
    default = Map.get(@default_config, key)

    result =
      cond do
        is_integer(default) -> parse_integer(value)
        is_float(default) -> parse_float(value)
        is_boolean(default) -> parse_boolean(value)
        true -> {:ok, value}
      end

    result
  end

  defp parse_integer(value) do
    case Integer.parse(value) do
      {int, ""} -> {:ok, int}
      _ -> :error
    end
  end

  defp parse_float(value) do
    case Float.parse(value) do
      {float, ""} -> {:ok, float}
      _ -> :error
    end
  end

  defp parse_boolean("true"), do: {:ok, true}
  defp parse_boolean("false"), do: {:ok, false}
  defp parse_boolean("1"), do: {:ok, true}
  defp parse_boolean("0"), do: {:ok, false}
  defp parse_boolean(_), do: :error

  defp validate_value(key, value) do
    case key do
      # Positive integer validations
      k when k in [:slow_query_threshold_ms, :auto_explain_threshold_ms, :query_cache_ttl_ms] ->
        is_integer(value) and value > 0

      k when k in [:query_cache_max_size, :ets_table_limit, :slow_query_log_limit] ->
        is_integer(value) and value > 0

      k when k in [:redis_pool_size, :kuzudb_pool_size, :http_pool_size, :ecto_pool_size] ->
        is_integer(value) and value > 0

      k when k in [:batch_max_concurrency, :batch_chunk_size, :stream_buffer_size] ->
        is_integer(value) and value > 0

      k when k in [:circuit_breaker_threshold, :circuit_breaker_half_open_max] ->
        is_integer(value) and value > 0

      k when k in [:cache_memory_limit_mb, :max_heap_size_mb] ->
        is_integer(value) and value > 0

      # Float validations (0.0 to 1.0)
      k when k in [:gc_pressure_threshold, :telemetry_sample_rate] ->
        is_float(value) and value >= 0.0 and value <= 1.0

      # Timeout validations
      k when k in [:query_timeout_ms, :batch_timeout_ms, :circuit_breaker_timeout_ms] ->
        is_integer(value) and value >= 0

      k when k in [:connection_timeout_ms, :metrics_window_ms, :health_check_interval_ms] ->
        is_integer(value) and value > 0

      # Pool count
      :http_pool_count ->
        is_integer(value) and value > 0

      # Statement cache
      :prepared_statement_cache_size ->
        is_integer(value) and value >= 0

      _ ->
        true
    end
  end

  defp validation_error_message(key, value) do
    "#{key}: invalid value #{inspect(value)}"
  end

  defp emit_update_telemetry(key, old_value, new_value) do
    :telemetry.execute(
      [:prismatic, :performance, :config, :update],
      %{count: 1},
      %{
        key: key,
        old_value: old_value,
        new_value: new_value,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  defp emit_reset_telemetry do
    :telemetry.execute(
      [:prismatic, :performance, :config, :reset],
      %{count: 1},
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end

  defp generate_recommendations(config) do
    recommendations = []

    # Check batch concurrency vs schedulers
    recommendations =
      if config.batch_max_concurrency < System.schedulers_online() do
        [
          "Consider increasing batch_max_concurrency to #{System.schedulers_online() * 2} (2x schedulers)"
          | recommendations
        ]
      else
        recommendations
      end

    # Check slow query threshold
    recommendations =
      if config.slow_query_threshold_ms > 100 do
        [
          "Consider lowering slow_query_threshold_ms to 50ms for better monitoring"
          | recommendations
        ]
      else
        recommendations
      end

    # Check cache size vs memory limit
    estimated_cache_mb = config.query_cache_max_size * 0.001

    recommendations =
      if estimated_cache_mb > config.cache_memory_limit_mb * 0.5 do
        [
          "Cache size may exceed memory limits; consider reducing query_cache_max_size"
          | recommendations
        ]
      else
        recommendations
      end

    # Check GC pressure threshold
    recommendations =
      if config.gc_pressure_threshold > 0.8 do
        [
          "High GC pressure threshold may cause memory issues; consider lowering to 0.7"
          | recommendations
        ]
      else
        recommendations
      end

    # Check pool sizes
    total_pool = config.redis_pool_size + config.kuzudb_pool_size + config.ecto_pool_size

    recommendations =
      if total_pool > 100 do
        [
          "Total connection pool size (#{total_pool}) is high; monitor file descriptor usage"
          | recommendations
        ]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end
end
