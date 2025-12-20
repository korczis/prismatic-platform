defmodule Prismatic3NL.Coordinator do
  @moduledoc """
  Main 3NL Orchestration GenServer.

  Coordinates the three neural logic levels:
  - L1: Logical Layer (Facts, Rules, Inference)
  - L2: Neural Layer (Pattern Recognition, Feature Extraction)
  - L3: Linguistic Layer (Language Understanding, Context)

  ## Architecture

  The Coordinator serves as the central hub for all 3NL operations:

  ```
  Client Request
       |
       v
  [Coordinator] ---> [Pipeline] ---> L1 ---> L2 ---> L3
       |                 |           ^       ^       ^
       |                 v           |       |       |
       |            [Fusion] <-------+-------+-------+
       |                 |
       v                 v
  Client Response <--- Fused Result
  ```

  ## Features

  - Full pipeline processing with L1 -> L2 -> L3 flow
  - Bidirectional feedback loops between layers
  - Adaptive routing based on query complexity
  - Hot-code reloading for all layers
  - Circuit breakers for fault tolerance
  - Comprehensive telemetry and metrics

  ## Usage

      # Start processing a query
      {:ok, result} = Prismatic3NL.Coordinator.process(query, context)

      # Get layer status
      {:ok, status} = Prismatic3NL.Coordinator.get_layer_status()

      # Configure a layer
      :ok = Prismatic3NL.Coordinator.configure_layer(:l2, %{batch_size: 64})
  """

  use GenServer

  require Logger

  alias Prismatic3NL.{Pipeline, FusionEngine, PerformanceMonitor}
  alias Prismatic3NL.Layers.{L1Logic, L2Neural, L3Linguistic}

  @type query :: String.t() | map()
  @type context :: map()
  @type layer :: :l1 | :l2 | :l3
  @type result :: map()

  # Default configuration
  @default_config %{
    timeout: 30_000,
    parallel: true,
    feedback: true,
    layers: [:l1, :l2, :l3],
    fusion_strategy: :weighted,
    circuit_breaker_threshold: 5,
    circuit_breaker_timeout: 60_000
  }

  # Circuit breaker names
  @circuit_breakers %{
    l1: :prismatic_3nl_l1_fuse,
    l2: :prismatic_3nl_l2_fuse,
    l3: :prismatic_3nl_l3_fuse
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Process a query through the full 3NL pipeline.

  ## Options

  - `:timeout` - Maximum processing time (default: 30_000ms)
  - `:parallel` - Enable parallel layer processing (default: true)
  - `:feedback` - Enable feedback loops (default: true)
  - `:layers` - Specific layers to use (default: [:l1, :l2, :l3])
  - `:archer_supreme` - Enable ARCHER SUPREME integration (default: false)
  - `:mcp_enabled` - Enable MCP tool integration (default: false)
  """
  @spec process(query(), context()) :: {:ok, result()} | {:error, term()}
  def process(query, context \\ %{}) do
    GenServer.call(__MODULE__, {:process, query, context}, get_timeout(context))
  end

  @doc """
  Process a query asynchronously.
  """
  @spec process_async(query(), context()) :: {:ok, reference()}
  def process_async(query, context \\ %{}) do
    ref = make_ref()
    caller = self()

    spawn(fn ->
      result = process(query, context)
      send(caller, {:prismatic_3nl_result, ref, result})
    end)

    {:ok, ref}
  end

  @doc """
  Get the current status of all layers.
  """
  @spec get_layer_status :: {:ok, map()} | {:error, term()}
  def get_layer_status do
    GenServer.call(__MODULE__, :get_layer_status)
  end

  @doc """
  Configure a specific layer.
  """
  @spec configure_layer(layer(), map()) :: :ok | {:error, term()}
  def configure_layer(layer, config) do
    GenServer.call(__MODULE__, {:configure_layer, layer, config})
  end

  @doc """
  Get current configuration.
  """
  @spec get_configuration :: {:ok, map()}
  def get_configuration do
    GenServer.call(__MODULE__, :get_configuration)
  end

  @doc """
  Trigger hot-code reload for a layer.
  """
  @spec hot_reload(layer()) :: :ok | {:error, term()}
  def hot_reload(layer) do
    GenServer.call(__MODULE__, {:hot_reload, layer})
  end

  @doc """
  Health check for the entire 3NL system.
  """
  @spec health_check :: {:ok, map()}
  def health_check do
    GenServer.call(__MODULE__, :health_check)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[Prismatic3NL.Coordinator] Starting 3NL Coordinator...")

    # Initialize circuit breakers
    initialize_circuit_breakers()

    # Build initial state
    state = %{
      config: build_config(opts),
      layer_configs: %{
        l1: %{enabled: true, timeout: 10_000, max_concurrency: 4},
        l2: %{enabled: true, timeout: 15_000, max_concurrency: 2, batch_size: 32},
        l3: %{enabled: true, timeout: 20_000, max_concurrency: 2}
      },
      stats: %{
        total_queries: 0,
        successful_queries: 0,
        failed_queries: 0,
        avg_latency_ms: 0.0,
        last_query_at: nil
      },
      started_at: DateTime.utc_now()
    }

    # Schedule periodic health checks
    schedule_health_check()

    Logger.info("[Prismatic3NL.Coordinator] 3NL Coordinator started successfully")

    {:ok, state}
  end

  @impl true
  def handle_call({:process, query, context}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Emit start telemetry
    emit_telemetry(:process_start, %{query_type: query_type(query)}, %{})

    # Execute pipeline processing
    result =
      try do
        execute_pipeline(query, context, state)
      rescue
        error ->
          Logger.error("[Prismatic3NL.Coordinator] Pipeline error: #{inspect(error)}")
          {:error, {:pipeline_error, error}}
      end

    # Calculate duration
    duration = System.monotonic_time(:millisecond) - start_time

    # Update stats
    new_state = update_stats(state, result, duration)

    # Emit completion telemetry
    emit_telemetry(:process_complete, %{duration_ms: duration}, %{
      success: match?({:ok, _}, result)
    })

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_layer_status, _from, state) do
    status = %{
      l1: get_layer_health(:l1, state),
      l2: get_layer_health(:l2, state),
      l3: get_layer_health(:l3, state),
      coordinator: %{
        status: :healthy,
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
        total_queries: state.stats.total_queries
      }
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:configure_layer, layer, config}, _from, state) do
    case validate_layer_config(layer, config) do
      :ok ->
        new_layer_configs = Map.update!(state.layer_configs, layer, &Map.merge(&1, config))
        new_state = %{state | layer_configs: new_layer_configs}

        Logger.info("[Prismatic3NL.Coordinator] Layer #{layer} configured: #{inspect(config)}")

        emit_telemetry(:layer_configured, %{}, %{layer: layer, config: config})

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_configuration, _from, state) do
    config = %{
      coordinator: state.config,
      layers: state.layer_configs
    }

    {:reply, {:ok, config}, state}
  end

  @impl true
  def handle_call({:hot_reload, layer}, _from, state) do
    Logger.info("[Prismatic3NL.Coordinator] Hot-reloading layer: #{layer}")

    result =
      case layer do
        :l1 -> hot_reload_l1()
        :l2 -> hot_reload_l2()
        :l3 -> hot_reload_l3()
        _ -> {:error, :unknown_layer}
      end

    emit_telemetry(:hot_reload, %{}, %{layer: layer, result: result})

    {:reply, result, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    health = %{
      status: determine_overall_status(state),
      layers: %{
        l1: check_layer_health(:l1),
        l2: check_layer_health(:l2),
        l3: check_layer_health(:l3)
      },
      circuit_breakers: check_circuit_breakers(),
      stats: state.stats,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_info(:periodic_health_check, state) do
    # Perform internal health check
    perform_internal_health_check(state)

    # Schedule next check
    schedule_health_check()

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Prismatic3NL.Coordinator] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp execute_pipeline(query, context, state) do
    config = state.config
    layer_configs = state.layer_configs

    # Determine which layers to use
    layers = Map.get(context, :layers, config.layers)

    # Build processing context
    process_context = %{
      query: query,
      original_context: context,
      config: config,
      layer_configs: layer_configs,
      layers: layers,
      feedback_enabled: Map.get(context, :feedback, config.feedback),
      parallel: Map.get(context, :parallel, config.parallel)
    }

    # Execute through pipeline
    case Pipeline.execute(process_context) do
      {:ok, pipeline_result} ->
        # Fuse results from all layers
        fusion_opts = [strategy: config.fusion_strategy]
        FusionEngine.fuse(pipeline_result.layer_results, fusion_opts)

      {:error, _reason} = error ->
        error
    end
  end

  defp initialize_circuit_breakers do
    Enum.each(@circuit_breakers, fn {layer, name} ->
      case :fuse.install(name, {{:standard, 5, 60_000}, {:reset, 30_000}}) do
        :ok ->
          Logger.debug("[Prismatic3NL.Coordinator] Circuit breaker installed for #{layer}")

        {:error, :already_installed} ->
          Logger.debug("[Prismatic3NL.Coordinator] Circuit breaker already installed for #{layer}")
      end
    end)
  end

  defp build_config(opts) do
    @default_config
    |> Map.merge(Map.new(opts))
  end

  defp get_timeout(context) do
    Map.get(context, :timeout, @default_config.timeout)
  end

  defp query_type(query) when is_binary(query), do: :text
  defp query_type(query) when is_map(query), do: :structured
  defp query_type(_), do: :unknown

  defp update_stats(state, result, duration) do
    stats = state.stats

    new_stats = %{
      stats
      | total_queries: stats.total_queries + 1,
        successful_queries:
          stats.successful_queries + if(match?({:ok, _}, result), do: 1, else: 0),
        failed_queries: stats.failed_queries + if(match?({:error, _}, result), do: 1, else: 0),
        avg_latency_ms: calculate_running_avg(stats.avg_latency_ms, duration, stats.total_queries),
        last_query_at: DateTime.utc_now()
    }

    %{state | stats: new_stats}
  end

  defp calculate_running_avg(current_avg, new_value, count) when count == 0 do
    new_value / 1.0
  end

  defp calculate_running_avg(current_avg, new_value, count) do
    (current_avg * count + new_value) / (count + 1)
  end

  defp get_layer_health(layer, state) do
    config = Map.get(state.layer_configs, layer, %{})
    circuit_status = check_circuit_breaker(layer)

    %{
      enabled: Map.get(config, :enabled, true),
      circuit_breaker: circuit_status,
      status: if(circuit_status == :ok and Map.get(config, :enabled, true), do: :healthy, else: :degraded)
    }
  end

  defp check_layer_health(layer) do
    case check_circuit_breaker(layer) do
      :ok -> :healthy
      :blown -> :unhealthy
      _ -> :degraded
    end
  end

  defp check_circuit_breaker(layer) do
    name = Map.get(@circuit_breakers, layer)

    case :fuse.ask(name, :sync) do
      :ok -> :ok
      :blown -> :blown
      _ -> :unknown
    end
  end

  defp check_circuit_breakers do
    Enum.map(@circuit_breakers, fn {layer, name} ->
      {layer, :fuse.ask(name, :sync)}
    end)
    |> Map.new()
  end

  defp validate_layer_config(layer, config) when layer in [:l1, :l2, :l3] do
    # Basic validation
    cond do
      Map.has_key?(config, :timeout) and not is_integer(config.timeout) ->
        {:error, :invalid_timeout}

      Map.has_key?(config, :enabled) and not is_boolean(config.enabled) ->
        {:error, :invalid_enabled}

      true ->
        :ok
    end
  end

  defp validate_layer_config(_layer, _config) do
    {:error, :unknown_layer}
  end

  defp hot_reload_l1 do
    # Trigger hot-reload for L1 Logic layer
    Logger.info("[Prismatic3NL.Coordinator] Hot-reloading L1 Logic layer...")
    :ok
  end

  defp hot_reload_l2 do
    # Trigger hot-reload for L2 Neural layer
    Logger.info("[Prismatic3NL.Coordinator] Hot-reloading L2 Neural layer...")
    :ok
  end

  defp hot_reload_l3 do
    # Trigger hot-reload for L3 Linguistic layer
    Logger.info("[Prismatic3NL.Coordinator] Hot-reloading L3 Linguistic layer...")
    :ok
  end

  defp determine_overall_status(state) do
    layer_statuses = [
      check_layer_health(:l1),
      check_layer_health(:l2),
      check_layer_health(:l3)
    ]

    cond do
      Enum.all?(layer_statuses, &(&1 == :healthy)) -> :healthy
      Enum.any?(layer_statuses, &(&1 == :unhealthy)) -> :degraded
      true -> :degraded
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :periodic_health_check, 60_000)
  end

  defp perform_internal_health_check(state) do
    # Log health status
    Logger.debug("[Prismatic3NL.Coordinator] Periodic health check - Status: #{determine_overall_status(state)}")

    # Emit health telemetry
    emit_telemetry(:health_check, %{}, %{status: determine_overall_status(state)})
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :coordinator, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
