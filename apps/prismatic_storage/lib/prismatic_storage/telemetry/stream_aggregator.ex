defmodule PrismaticStorage.Telemetry.StreamAggregator do
  @moduledoc """
  Real-time data aggregation and streaming telemetry processor.

  This module provides high-performance stream processing for telemetry data,
  aggregating metrics in real-time and broadcasting to LiveView dashboards.
  It uses GenStage for backpressure-aware processing and maintains sliding
  window aggregations for efficient dashboard updates.

  ## Features

  - **Stream Processing** - High-throughput telemetry event processing
  - **Real-time Aggregation** - Sliding window aggregations with configurable intervals
  - **Backpressure Management** - GenStage-based flow control for system stability
  - **Dashboard Broadcasting** - Phoenix PubSub integration for LiveView updates
  - **Metric Windowing** - Time-based and count-based aggregation windows
  - **Performance Optimization** - Batch processing and efficient data structures
  - **Historical Retention** - Configurable data retention with automatic cleanup

  ## Architecture

  The stream aggregator follows a producer-consumer pattern:

      Telemetry Events → Producer → Aggregator → Dashboard Broadcaster
                                  ↓
                              Historical Storage

  ## Usage

      # Start the stream aggregator
      {:ok, pid} = PrismaticStorage.Telemetry.StreamAggregator.start_link([])
      
      # Subscribe to aggregated metrics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:dashboard")
      
  ## Configuration

      config :prismatic_storage, PrismaticStorage.Telemetry.StreamAggregator,
        aggregation_window: :timer.seconds(5),
        max_batch_size: 1000,
        dashboard_broadcast_interval: :timer.seconds(2),
        retention_hours: 24

  ## Telemetry Events Consumed

  - `[:prismatic_storage, :operation, :*]` - All storage operation events
  - `[:prismatic_storage, :system, :*]` - System metrics events
  - `[:prismatic_storage, :adapter, :*]` - Adapter health and performance events
  - `[:prismatic_storage, :metrics, :*]` - Aggregated metrics events

  ## Dashboard Events Broadcasted

  - `update_dashboard_metrics` - Real-time dashboard metric updates
  - `update_operations` - Operations per second updates
  - `update_latency` - Latency distribution updates
  - `update_error_rate` - Error rate trend updates
  - `update_system_health` - System health overview updates
  """

  use GenStage
  require Logger

  @default_aggregation_window :timer.seconds(5)
  @default_max_batch_size 1000
  @default_broadcast_interval :timer.seconds(2)
  @default_retention_hours 24
  # 5-second windows
  @max_retained_windows div(@default_retention_hours * 3600, 5)

  defstruct [
    :aggregation_window,
    :max_batch_size,
    :broadcast_interval,
    :broadcast_timer_ref,

    # Sliding window aggregations
    current_window: %{},
    window_start_time: nil,
    historical_windows: [],

    # Real-time metrics for dashboard
    operations_per_second: 0.0,
    avg_latency_ms: 0.0,
    error_rate_percent: 0.0,
    system_health_score: 100,

    # Adapter-specific metrics
    adapter_metrics: %{},

    # Event counters
    events_processed: 0,
    events_aggregated: 0,
    broadcasts_sent: 0
  ]

  ## Public API

  @doc """
  Starts the stream aggregator as a GenStage consumer.

  ## Options

  - `:aggregation_window` - Window size for metric aggregation (default: 5s)
  - `:max_batch_size` - Maximum events to process in one batch (default: 1000)
  - `:broadcast_interval` - How often to broadcast to dashboards (default: 2s)
  - `:name` - Process name for registration (default: __MODULE__)
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets current aggregated metrics.
  """
  @spec get_current_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_current_metrics(server \\ __MODULE__) do
    GenStage.call(server, :get_current_metrics)
  end

  @doc """
  Gets historical aggregated data for trend analysis.
  """
  @spec get_historical_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_historical_data(metric_type, limit \\ 50, server \\ __MODULE__) do
    GenStage.call(server, {:get_historical_data, metric_type, limit})
  end

  @doc """
  Gets processing statistics for monitoring the aggregator itself.
  """
  @spec get_processing_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_processing_stats(server \\ __MODULE__) do
    GenStage.call(server, :get_processing_stats)
  end

  @doc """
  Manually triggers a dashboard broadcast.
  """
  @spec trigger_broadcast(term()) :: term()
  def trigger_broadcast(server \\ __MODULE__) do
    GenStage.cast(server, :trigger_broadcast)
  end

  ## GenStage Implementation

  @impl true
  def init(opts) do
    aggregation_window = Keyword.get(opts, :aggregation_window, @default_aggregation_window)
    max_batch_size = Keyword.get(opts, :max_batch_size, @default_max_batch_size)
    broadcast_interval = Keyword.get(opts, :broadcast_interval, @default_broadcast_interval)

    # Attach to telemetry events
    attach_telemetry_handlers()

    state = %__MODULE__{
      aggregation_window: aggregation_window,
      max_batch_size: max_batch_size,
      broadcast_interval: broadcast_interval,
      window_start_time:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Schedule first broadcast
    broadcast_timer = Process.send_after(self(), :broadcast_dashboard, broadcast_interval)

    Logger.info("Stream aggregator started with #{aggregation_window}ms window")

    {:consumer, %{state | broadcast_timer_ref: broadcast_timer}, subscribe_to: []}
  end

  @impl true
  def handle_call(:get_current_metrics, _from, state) do
    metrics = build_current_metrics(state)
    {:reply, metrics, [], state}
  end

  @impl true
  def handle_call({:get_historical_data, metric_type, limit}, _from, state) do
    historical_data = extract_historical_data(state.historical_windows, metric_type, limit)
    {:reply, historical_data, [], state}
  end

  @impl true
  def handle_call(:get_processing_stats, _from, state) do
    stats = %{
      events_processed: state.events_processed,
      events_aggregated: state.events_aggregated,
      broadcasts_sent: state.broadcasts_sent,
      current_window_size: map_size(state.current_window),
      historical_windows_count: length(state.historical_windows),
      aggregation_window_ms: state.aggregation_window,
      last_broadcast:
        DateTime.add(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          -state.broadcast_interval,
          :millisecond
        )
    }

    {:reply, stats, [], state}
  end

  @impl true
  def handle_cast(:trigger_broadcast, state) do
    new_state = broadcast_to_dashboard(state)
    {:noreply, [], new_state}
  end

  @impl true
  @spec handle_events(term(), term(), term()) :: term()
  @impl true
  def handle_events(events, _from, state) do
    # Process events in batches for efficiency
    new_state =
      events
      |> Enum.chunk_every(state.max_batch_size)
      |> Enum.reduce(state, &process_event_batch/2)

    # Check if we need to rotate the aggregation window
    final_state = maybe_rotate_window(new_state)

    {:noreply, [], final_state}
  end

  @impl true
  def handle_info(:broadcast_dashboard, state) do
    # Broadcast current metrics to dashboard
    new_state = broadcast_to_dashboard(state)

    # Schedule next broadcast
    broadcast_timer = Process.send_after(self(), :broadcast_dashboard, state.broadcast_interval)

    {:noreply, [], %{new_state | broadcast_timer_ref: broadcast_timer}}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    # Handle telemetry events directly (alternative to GenStage events)
    telemetry_event = %{
      name: event_name,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    new_state = process_single_event(state, telemetry_event)
    {:noreply, [], new_state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(_reason, state) do
    if state.broadcast_timer_ref, do: Process.cancel_timer(state.broadcast_timer_ref)
    detach_telemetry_handlers()
    :ok
  end

  ## Private Functions - Event Processing

  defp process_event_batch(events, state) do
    Enum.reduce(events, state, &process_single_event/2)
  end

  defp process_single_event(state, event) do
    # Route event to appropriate aggregation handler
    updated_state =
      case event do
        %{name: [:prismatic_storage, :operation, operation_type]} ->
          aggregate_operation_event(state, operation_type, event)

        %{name: [:prismatic_storage, :system, system_type]} ->
          aggregate_system_event(state, system_type, event)

        %{name: [:prismatic_storage, :adapter, adapter_event]} ->
          aggregate_adapter_event(state, adapter_event, event)

        %{name: [:prismatic_storage, :metrics, metric_type]} ->
          aggregate_metric_event(state, metric_type, event)

        _ ->
          # Unknown event type, log and continue
          Logger.debug("Unhandled telemetry event: #{inspect(event.name)}")
          state
      end

    %{updated_state | events_processed: updated_state.events_processed + 1}
  end

  defp aggregate_operation_event(state, operation_type, event) do
    window_key = {:operation, operation_type}
    current_count = get_in(state.current_window, [window_key, :count]) || 0
    current_total_duration = get_in(state.current_window, [window_key, :total_duration_us]) || 0
    current_errors = get_in(state.current_window, [window_key, :errors]) || 0

    # Extract metrics from event
    duration_us = Map.get(event.measurements, :duration, 0)
    is_error = operation_type == :exception
    adapter = Map.get(event.metadata, :adapter)

    # Update window aggregations
    updated_window =
      put_in(state.current_window, [window_key], %{
        count: current_count + 1,
        total_duration_us: current_total_duration + duration_us,
        errors: current_errors + if(is_error, do: 1, else: 0),
        last_updated:
          event.timestamp ||
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    # Update adapter-specific metrics
    updated_adapter_metrics =
      update_adapter_aggregation(
        state.adapter_metrics,
        adapter,
        operation_type,
        duration_us,
        is_error
      )

    %{state | current_window: updated_window, adapter_metrics: updated_adapter_metrics}
  end

  defp aggregate_system_event(state, system_type, event) do
    window_key = {:system, system_type}

    # Extract system metrics based on type
    metrics =
      case system_type do
        :cpu ->
          %{
            usage_percent: Map.get(event.measurements, :usage_percent, 0),
            load_average: Map.get(event.measurements, :load_average, 0),
            temperature: Map.get(event.measurements, :temperature, 0)
          }

        :memory ->
          %{
            usage_percent: Map.get(event.measurements, :usage_percent, 0),
            available_bytes: Map.get(event.measurements, :available_bytes, 0),
            vm_usage_bytes: Map.get(event.measurements, :vm_usage_bytes, 0)
          }

        :disk ->
          %{
            usage_percent: Map.get(event.measurements, :usage_percent, 0),
            read_bytes_per_sec: Map.get(event.measurements, :read_bytes_per_sec, 0),
            write_bytes_per_sec: Map.get(event.measurements, :write_bytes_per_sec, 0)
          }

        :aggregated ->
          %{
            health_score: Map.get(event.measurements, :overall_health_score, 100),
            uptime_seconds: Map.get(event.measurements, :uptime_seconds, 0)
          }

        _ ->
          %{}
      end

    # Store latest system metrics
    updated_window =
      put_in(state.current_window, [window_key], %{
        latest_metrics: metrics,
        last_updated:
          event.timestamp ||
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    # Update real-time system health score if available
    new_health_score =
      if system_type == :aggregated and Map.get(metrics, :health_score) do
        metrics.health_score
      else
        state.system_health_score
      end

    %{state | current_window: updated_window, system_health_score: new_health_score}
  end

  defp aggregate_adapter_event(state, adapter_event, event) do
    adapter = Map.get(event.metadata, :adapter)
    window_key = {:adapter, adapter, adapter_event}

    metrics =
      case adapter_event do
        :health_check ->
          %{
            healthy: Map.get(event.measurements, :healthy, 0),
            response_time_ms: Map.get(event.measurements, :response_time_ms, 0),
            memory_usage_bytes: Map.get(event.measurements, :memory_usage_bytes, 0)
          }

        :performance ->
          %{
            avg_response_time: Map.get(event.measurements, :avg_response_time, 0),
            availability_percent: Map.get(event.measurements, :availability_percent, 0),
            total_checks: Map.get(event.measurements, :total_checks, 0)
          }

        _ ->
          %{}
      end

    updated_window =
      put_in(state.current_window, [window_key], %{
        latest_metrics: metrics,
        last_updated:
          event.timestamp ||
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    %{state | current_window: updated_window}
  end

  defp aggregate_metric_event(state, metric_type, event) do
    window_key = {:metrics, metric_type}

    # Store pre-aggregated metrics from other collectors
    metrics = event.measurements || %{}

    updated_window =
      put_in(state.current_window, [window_key], %{
        aggregated_metrics: metrics,
        metadata: event.metadata || %{},
        last_updated:
          event.timestamp ||
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })

    # Update real-time dashboard metrics
    new_state =
      case metric_type do
        :throughput ->
          ops_per_sec = Map.get(metrics, :current_ops_per_sec) || state.operations_per_second
          %{state | operations_per_second: ops_per_sec}

        :latency ->
          avg_latency = Map.get(metrics, :avg_latency_ms) || state.avg_latency_ms
          %{state | avg_latency_ms: avg_latency}

        :errors ->
          error_rate = Map.get(metrics, :error_rate_percent) || state.error_rate_percent
          %{state | error_rate_percent: error_rate}

        _ ->
          state
      end

    %{new_state | current_window: updated_window}
  end

  defp update_adapter_aggregation(adapter_metrics, adapter, operation_type, duration_us, is_error) do
    current =
      Map.get(adapter_metrics, adapter, %{
        total_operations: 0,
        total_duration_us: 0,
        errors: 0,
        last_operation: nil
      })

    updated = %{
      total_operations: current.total_operations + 1,
      total_duration_us: current.total_duration_us + duration_us,
      errors: current.errors + if(is_error, do: 1, else: 0),
      last_operation: operation_type
    }

    Map.put(adapter_metrics, adapter, updated)
  end

  ## Private Functions - Window Management

  defp maybe_rotate_window(state) do
    window_age =
      DateTime.diff(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        state.window_start_time,
        :millisecond
      )

    if window_age >= state.aggregation_window do
      rotate_aggregation_window(state)
    else
      state
    end
  end

  defp rotate_aggregation_window(state) do
    # Calculate final aggregations for the current window
    finalized_window = finalize_window_aggregations(state.current_window, state.adapter_metrics)

    # Add to historical windows
    historical_entry = %{
      window_start: state.window_start_time,
      window_end: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      aggregations: finalized_window,
      adapter_summaries: summarize_adapter_metrics(state.adapter_metrics)
    }

    new_historical =
      [historical_entry | state.historical_windows]
      |> Enum.take(@max_retained_windows)

    # Reset current window
    %{
      state
      | current_window: %{},
        adapter_metrics: %{},
        window_start_time:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        historical_windows: new_historical,
        events_aggregated: state.events_aggregated + map_size(state.current_window)
    }
  end

  defp finalize_window_aggregations(current_window, _adapter_metrics) do
    Enum.reduce(current_window, %{}, fn {key, data}, acc ->
      finalized_data =
        case key do
          {:operation, _operation_type} ->
            # Calculate rates and averages
            %{
              count: data.count,
              # Assuming 5-second windows
              operations_per_second: data.count / 5.0,
              avg_latency_ms:
                if(data.count > 0, do: data.total_duration_us / data.count / 1000, else: 0),
              error_rate: if(data.count > 0, do: data.errors / data.count, else: 0)
            }

          {:system, _system_type} ->
            data.latest_metrics

          {:adapter, _adapter, _event} ->
            data.latest_metrics

          {:metrics, _metric_type} ->
            data.aggregated_metrics

          _ ->
            data
        end

      Map.put(acc, key, finalized_data)
    end)
  end

  defp summarize_adapter_metrics(adapter_metrics) do
    Enum.reduce(adapter_metrics, %{}, fn {adapter, metrics}, acc ->
      summary = %{
        operations_per_second: metrics.total_operations / 5.0,
        avg_latency_ms:
          if(metrics.total_operations > 0,
            do: metrics.total_duration_us / metrics.total_operations / 1000,
            else: 0
          ),
        error_rate:
          if(metrics.total_operations > 0, do: metrics.errors / metrics.total_operations, else: 0),
        total_operations: metrics.total_operations
      }

      Map.put(acc, adapter, summary)
    end)
  end

  ## Private Functions - Dashboard Broadcasting

  defp broadcast_to_dashboard(state) do
    # Build comprehensive dashboard update
    dashboard_data = build_dashboard_data(state)

    # Broadcast different types of updates
    broadcast_operations_update(dashboard_data.operations)
    broadcast_latency_update(dashboard_data.latency)
    broadcast_error_rate_update(dashboard_data.errors)
    broadcast_system_health_update(dashboard_data.system)
    broadcast_adapter_updates(dashboard_data.adapters)

    # Broadcast consolidated dashboard metrics
    safe_broadcast(
      "metrics:dashboard",
      {:update_dashboard_metrics, dashboard_data.consolidated}
    )

    %{state | broadcasts_sent: state.broadcasts_sent + 1}
  end

  defp build_dashboard_data(state) do
    # Extract current metrics for dashboard
    current_metrics = build_current_metrics(state)

    %{
      operations: %{
        current_ops_per_sec: state.operations_per_second,
        trend_data: extract_operations_trend(state.historical_windows)
      },
      latency: %{
        current_latency: state.avg_latency_ms,
        trend_data: extract_latency_trend(state.historical_windows)
      },
      errors: %{
        current_error_rate: state.error_rate_percent,
        trend_data: extract_error_trend(state.historical_windows)
      },
      system: %{
        health_score: state.system_health_score,
        cpu_usage: extract_latest_system_metric(state.current_window, :cpu, :usage_percent),
        memory_usage: extract_latest_system_metric(state.current_window, :memory, :usage_percent),
        disk_usage: extract_latest_system_metric(state.current_window, :disk, :usage_percent)
      },
      adapters: build_adapter_dashboard_data(state.adapter_metrics, state.current_window),
      consolidated: current_metrics
    }
  end

  defp broadcast_operations_update(operations_data) do
    safe_broadcast(
      "metrics:operations",
      {:update_operations, operations_data.current_ops_per_sec}
    )
  end

  defp broadcast_latency_update(latency_data) do
    safe_broadcast(
      "metrics:latency",
      {:update_latency, latency_data.current_latency}
    )
  end

  defp broadcast_error_rate_update(error_data) do
    safe_broadcast(
      "metrics:errors",
      {:update_error_rate, error_data.current_error_rate}
    )
  end

  defp broadcast_system_health_update(system_data) do
    safe_broadcast(
      "metrics:system",
      {:update_system_health, system_data}
    )
  end

  defp broadcast_adapter_updates(adapter_data) do
    safe_broadcast(
      "metrics:adapters",
      {:update_adapters, adapter_data}
    )
  end

  defp safe_broadcast(topic, message) do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        # PubSub not available (e.g., in tests), skip broadcast
        :ok

      _pid ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
    end
  end

  ## Private Functions - Data Extraction

  defp build_current_metrics(state) do
    %{
      operations_per_second: state.operations_per_second,
      avg_latency_ms: state.avg_latency_ms,
      error_rate_percent: state.error_rate_percent,
      system_health_score: state.system_health_score,
      active_adapters: map_size(state.adapter_metrics),
      events_processed: state.events_processed,
      window_start: state.window_start_time,
      last_updated: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp extract_historical_data(historical_windows, metric_type, limit) do
    historical_windows
    |> Enum.take(limit)
    |> Enum.map(fn window ->
      case metric_type do
        :operations ->
          ops_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

          %{
            timestamp: window.window_end,
            operations_per_second: Map.get(ops_data, :operations_per_second, 0),
            total_operations: Map.get(ops_data, :count, 0)
          }

        :latency ->
          latency_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

          %{
            timestamp: window.window_end,
            avg_latency_ms: Map.get(latency_data, :avg_latency_ms, 0)
          }

        :errors ->
          error_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

          %{
            timestamp: window.window_end,
            error_rate: Map.get(error_data, :error_rate, 0)
          }

        :system_health ->
          health_data = get_in(window.aggregations, [{:system, :aggregated}]) || %{}

          %{
            timestamp: window.window_end,
            health_score: Map.get(health_data, :health_score, 100)
          }

        _ ->
          %{timestamp: window.window_end, data: window.aggregations}
      end
    end)
    # Most recent first
    |> Enum.reverse()
  end

  defp extract_operations_trend(historical_windows) do
    Enum.take(historical_windows, 20)
    |> Enum.map(fn window ->
      ops_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

      %{
        timestamp: DateTime.to_unix(window.window_end),
        value: Map.get(ops_data, :operations_per_second, 0)
      }
    end)
    |> Enum.reverse()
  end

  defp extract_latency_trend(historical_windows) do
    Enum.take(historical_windows, 20)
    |> Enum.map(fn window ->
      latency_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

      %{
        timestamp: DateTime.to_unix(window.window_end),
        value: Map.get(latency_data, :avg_latency_ms, 0)
      }
    end)
    |> Enum.reverse()
  end

  defp extract_error_trend(historical_windows) do
    Enum.take(historical_windows, 20)
    |> Enum.map(fn window ->
      error_data = get_in(window.aggregations, [{:operation, :stop}]) || %{}

      %{
        timestamp: DateTime.to_unix(window.window_end),
        # Convert to percentage
        value: Map.get(error_data, :error_rate, 0) * 100
      }
    end)
    |> Enum.reverse()
  end

  defp extract_latest_system_metric(current_window, system_type, metric_key) do
    get_in(current_window, [{:system, system_type}, :latest_metrics, metric_key]) || 0
  end

  defp build_adapter_dashboard_data(adapter_metrics, current_window) do
    Enum.map(adapter_metrics, fn {adapter, metrics} ->
      # Get latest health data for this adapter
      health_data =
        get_in(current_window, [{:adapter, adapter, :health_check}, :latest_metrics]) || %{}

      %{
        name: to_string(adapter),
        operations_per_second: metrics.total_operations / 5.0,
        avg_latency_ms:
          if(metrics.total_operations > 0,
            do: metrics.total_duration_us / metrics.total_operations / 1000,
            else: 0
          ),
        error_rate_percent:
          if(metrics.total_operations > 0,
            do: metrics.errors / metrics.total_operations * 100,
            else: 0
          ),
        healthy: Map.get(health_data, :healthy, 0) > 0,
        status: if(Map.get(health_data, :healthy, 0) > 0, do: "healthy", else: "degraded")
      }
    end)
  end

  ## Private Functions - Telemetry Integration

  defp attach_telemetry_handlers do
    handler_id = "#{__MODULE__}-telemetry-handler"

    # Subscribe to all prismatic_storage telemetry events
    events = [
      [:prismatic_storage, :operation, :start],
      [:prismatic_storage, :operation, :stop],
      [:prismatic_storage, :operation, :exception],
      [:prismatic_storage, :system, :cpu],
      [:prismatic_storage, :system, :memory],
      [:prismatic_storage, :system, :disk],
      [:prismatic_storage, :system, :aggregated],
      [:prismatic_storage, :adapter, :health_check],
      [:prismatic_storage, :adapter, :performance],
      [:prismatic_storage, :metrics, :operations],
      [:prismatic_storage, :metrics, :throughput],
      [:prismatic_storage, :metrics, :latency],
      [:prismatic_storage, :metrics, :errors]
    ]

    :telemetry.attach_many(
      handler_id,
      events,
      &handle_telemetry_event/4,
      %{aggregator_pid: self()}
    )
  end

  defp detach_telemetry_handlers do
    handler_id = "#{__MODULE__}-telemetry-handler"
    :telemetry.detach(handler_id)
  end

  @spec handle_telemetry_event(term(), term(), term(), term()) :: term()
  def handle_telemetry_event(event_name, measurements, metadata, %{aggregator_pid: pid}) do
    # Send telemetry event to the aggregator process
    send(pid, {:telemetry_event, event_name, measurements, metadata})
  end
end
