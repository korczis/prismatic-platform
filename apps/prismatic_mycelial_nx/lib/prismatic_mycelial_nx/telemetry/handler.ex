defmodule PrismaticMycelialNx.Telemetry.Handler do
  @moduledoc """
  Telemetry handler for Mycelial NX components.

  Provides centralized telemetry handling for all Mycelial NX
  events including cache, flow, graph, and registry operations.

  ## Events

  ### Cache Events
  - `[:prismatic_mycelial_nx, :cache, :hit]` - Cache hit
  - `[:prismatic_mycelial_nx, :cache, :miss]` - Cache miss
  - `[:prismatic_mycelial_nx, :cache, :put]` - Cache write
  - `[:prismatic_mycelial_nx, :cache, :delete]` - Cache delete

  ### Flow Events
  - `[:prismatic_mycelial_nx, :flow, :cache_hit]` - Flow cached operation hit
  - `[:prismatic_mycelial_nx, :flow, :cache_miss]` - Flow cached operation miss
  - `[:prismatic_mycelial_nx, :flow, :checkpoint]` - Incremental reduce checkpoint

  ### Graph Events
  - `[:prismatic_mycelial_nx, :graph, :node_added]` - Node added to graph
  - `[:prismatic_mycelial_nx, :graph, :edge_added]` - Edge added to graph
  - `[:prismatic_mycelial_nx, :graph, :topological_sort]` - Sort completed

  ### Registry Events
  - `[:prismatic_mycelial_nx, :registry, :register]` - Component registered
  - `[:prismatic_mycelial_nx, :registry, :unregister]` - Component unregistered
  - `[:prismatic_mycelial_nx, :registry, :lookup]` - Component lookup

  ## Usage

      # Attach handlers on application start
      PrismaticMycelialNx.Telemetry.Handler.attach()

      # With custom handler
      PrismaticMycelialNx.Telemetry.Handler.attach(
        handler_fn: &MyModule.handle_event/4
      )

  ## Metrics Aggregation

  The handler can aggregate metrics for reporting:

      metrics = PrismaticMycelialNx.Telemetry.Handler.get_metrics()
      # => %{cache_hits: 1234, cache_misses: 56, ...}
  """

  require Logger

  @events [
    # Cache events
    [:prismatic_mycelial_nx, :cache, :hit],
    [:prismatic_mycelial_nx, :cache, :miss],
    [:prismatic_mycelial_nx, :cache, :put],
    [:prismatic_mycelial_nx, :cache, :delete],
    # Flow events
    [:prismatic_mycelial_nx, :flow, :cache_hit],
    [:prismatic_mycelial_nx, :flow, :cache_miss],
    [:prismatic_mycelial_nx, :flow, :cache_expired],
    [:prismatic_mycelial_nx, :flow, :checkpoint],
    # Graph events
    [:prismatic_mycelial_nx, :graph, :node_added],
    [:prismatic_mycelial_nx, :graph, :edge_added],
    [:prismatic_mycelial_nx, :graph, :topological_sort],
    [:prismatic_mycelial_nx, :graph, :affected_analysis],
    # Registry events
    [:prismatic_mycelial_nx, :registry, :register],
    [:prismatic_mycelial_nx, :registry, :unregister],
    [:prismatic_mycelial_nx, :registry, :lookup]
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Attaches telemetry handlers for all Mycelial NX events.

  ## Options

  - `:handler_fn` - Custom handler function
  - `:log_level` - Log level for events (default: :debug)
  - `:metrics` - Enable metrics collection (default: true)

  ## Examples

      # Default handlers
      :ok = Handler.attach()

      # With custom handler
      :ok = Handler.attach(handler_fn: &MyModule.handle_event/4)
  """
  @spec attach(keyword()) :: :ok
  def attach(opts \\ []) do
    handler_fn = Keyword.get(opts, :handler_fn, &__MODULE__.handle_event/4)
    config = %{
      log_level: Keyword.get(opts, :log_level, :debug),
      metrics: Keyword.get(opts, :metrics, true)
    }

    :telemetry.attach_many(
      "prismatic-mycelial-nx-handler",
      @events,
      handler_fn,
      config
    )

    # Initialize metrics storage
    if config.metrics do
      init_metrics_storage()
    end

    Logger.info("[Telemetry] Attached Mycelial NX handlers for #{length(@events)} events")
    :ok
  end

  @doc """
  Detaches all Mycelial NX telemetry handlers.
  """
  @spec detach() :: :ok | {:error, :not_found}
  def detach do
    :telemetry.detach("prismatic-mycelial-nx-handler")
  end

  @doc """
  Returns current metrics.

  ## Returns

  Map of metric name => value.

  ## Examples

      %{
        cache_hits: 1234,
        cache_misses: 56,
        cache_hit_rate: 0.956,
        flow_checkpoints: 10,
        graph_nodes_added: 500
      } = Handler.get_metrics()
  """
  @spec get_metrics() :: map()
  def get_metrics do
    case :persistent_term.get({__MODULE__, :metrics}, nil) do
      nil -> %{}
      metrics -> calculate_derived_metrics(metrics)
    end
  end

  @doc """
  Resets all metrics to zero.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    init_metrics_storage()
    :ok
  end

  @doc """
  Returns the list of tracked events.
  """
  @spec events() :: [[atom()]]
  def events, do: @events

  # ============================================================================
  # Event Handler
  # ============================================================================

  @doc false
  def handle_event(event, measurements, metadata, config) do
    # Log event
    if config.log_level do
      log_event(event, measurements, metadata, config.log_level)
    end

    # Update metrics
    if config.metrics do
      update_metrics(event, measurements, metadata)
    end

    :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp init_metrics_storage do
    metrics = %{
      cache_hits: 0,
      cache_misses: 0,
      cache_puts: 0,
      cache_deletes: 0,
      flow_cache_hits: 0,
      flow_cache_misses: 0,
      flow_checkpoints: 0,
      graph_nodes_added: 0,
      graph_edges_added: 0,
      graph_sorts: 0,
      registry_registers: 0,
      registry_unregisters: 0,
      registry_lookups: 0,
      total_cache_duration_us: 0,
      total_graph_duration_us: 0
    }

    :persistent_term.put({__MODULE__, :metrics}, metrics)
  end

  defp update_metrics(event, measurements, _metadata) do
    metrics = :persistent_term.get({__MODULE__, :metrics}, %{})

    updated =
      case event do
        [:prismatic_mycelial_nx, :cache, :hit] ->
          metrics
          |> Map.update(:cache_hits, 1, &(&1 + 1))
          |> Map.update(:total_cache_duration_us, 0, &(&1 + Map.get(measurements, :duration, 0)))

        [:prismatic_mycelial_nx, :cache, :miss] ->
          metrics
          |> Map.update(:cache_misses, 1, &(&1 + 1))
          |> Map.update(:total_cache_duration_us, 0, &(&1 + Map.get(measurements, :duration, 0)))

        [:prismatic_mycelial_nx, :cache, :put] ->
          Map.update(metrics, :cache_puts, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :cache, :delete] ->
          Map.update(metrics, :cache_deletes, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :flow, :cache_hit] ->
          Map.update(metrics, :flow_cache_hits, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :flow, :cache_miss] ->
          Map.update(metrics, :flow_cache_misses, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :flow, :cache_expired] ->
          Map.update(metrics, :flow_cache_misses, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :flow, :checkpoint] ->
          Map.update(metrics, :flow_checkpoints, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :graph, :node_added] ->
          Map.update(metrics, :graph_nodes_added, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :graph, :edge_added] ->
          Map.update(metrics, :graph_edges_added, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :graph, :topological_sort] ->
          metrics
          |> Map.update(:graph_sorts, 1, &(&1 + 1))
          |> Map.update(:total_graph_duration_us, 0, &(&1 + Map.get(measurements, :duration, 0)))

        [:prismatic_mycelial_nx, :graph, :affected_analysis] ->
          Map.update(metrics, :total_graph_duration_us, 0, &(&1 + Map.get(measurements, :duration, 0)))

        [:prismatic_mycelial_nx, :registry, :register] ->
          Map.update(metrics, :registry_registers, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :registry, :unregister] ->
          Map.update(metrics, :registry_unregisters, 1, &(&1 + 1))

        [:prismatic_mycelial_nx, :registry, :lookup] ->
          Map.update(metrics, :registry_lookups, 1, &(&1 + 1))

        _ ->
          metrics
      end

    :persistent_term.put({__MODULE__, :metrics}, updated)
  end

  defp calculate_derived_metrics(metrics) do
    total_cache_ops = metrics.cache_hits + metrics.cache_misses

    cache_hit_rate =
      if total_cache_ops > 0 do
        Float.round(metrics.cache_hits / total_cache_ops, 4)
      else
        0.0
      end

    avg_cache_duration_us =
      if total_cache_ops > 0 do
        Float.round(metrics.total_cache_duration_us / total_cache_ops, 2)
      else
        0.0
      end

    flow_total = metrics.flow_cache_hits + metrics.flow_cache_misses

    flow_cache_hit_rate =
      if flow_total > 0 do
        Float.round(metrics.flow_cache_hits / flow_total, 4)
      else
        0.0
      end

    metrics
    |> Map.put(:cache_hit_rate, cache_hit_rate)
    |> Map.put(:avg_cache_duration_us, avg_cache_duration_us)
    |> Map.put(:flow_cache_hit_rate, flow_cache_hit_rate)
  end

  defp log_event(event, measurements, metadata, level) do
    event_name = Enum.join(event, ".")

    message =
      "[Telemetry] #{event_name} - measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}"

    case level do
      :debug -> Logger.debug(message)
      :info -> Logger.info(message)
      :warning -> Logger.warning(message)
      :error -> Logger.error(message)
      _ -> :ok
    end
  end
end
