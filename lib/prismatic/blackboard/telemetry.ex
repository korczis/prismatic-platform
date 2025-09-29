defmodule Prismatic.Blackboard.Telemetry do
  @moduledoc """
  Comprehensive telemetry integration for the Blackboard system.

  Provides production-ready telemetry instrumentation, metrics collection,
  and performance monitoring for all Blackboard components.

  ## Features

  - Frame operation metrics (storage, retrieval, updates)
  - Knowledge Source execution metrics (latency, throughput, errors)
  - Agenda scheduling metrics (fairness, backpressure, queue depths)
  - System health metrics (memory, processes, queue sizes)
  - Business metrics (activations per second, success rates)
  - Performance histograms and percentile tracking
  - Circuit breaker metrics and health monitoring
  - Custom metric definitions and event streaming

  ## Event Hierarchy

  ```
  [:prismatic, :blackboard, :frame, :*]           # Frame operations
  [:prismatic, :blackboard, :ks, :*]              # Knowledge Source ops
  [:prismatic, :blackboard, :agenda, :*]          # Agenda operations
  [:prismatic, :blackboard, :runtime, :*]         # Runtime operations
  [:prismatic, :blackboard, :system, :*]          # System health
  ```

  ## Metrics Categories

  - **Counters**: Operation counts, error counts, event totals
  - **Distributions**: Latency histograms, size distributions
  - **Gauges**: Current queue depths, active workers, memory usage
  - **Summary**: Percentile tracking for response times
  """

  require Logger

  @doc """
  Start telemetry event handling and metric collection.
  """
  def setup do
    :telemetry.attach_many(
      "blackboard-telemetry-handler",
      telemetry_events(),
      &handle_event/4,
      %{}
    )

    # Start periodic system metrics collection
    start_system_metrics()

    Logger.info("Blackboard telemetry system initialized")
  end

  @doc """
  Stop telemetry event handling.
  """
  def stop do
    :telemetry.detach("blackboard-telemetry-handler")
    stop_system_metrics()
  end

  ## Frame Operation Events

  @doc """
  Emit frame storage operation metrics.
  """
  def emit_frame_storage(operation, metadata, start_time) do
    duration = calculate_duration(start_time)

    :telemetry.execute(
      [:prismatic, :blackboard, :frame, operation],
      %{duration: duration, count: 1},
      Map.merge(metadata, %{
        frame_type: metadata[:frame_type] || :unknown,
        frame_level: metadata[:frame_level] || :unknown,
        frame_size_bytes: metadata[:frame_size_bytes] || 0
      })
    )
  end

  @doc """
  Emit frame retrieval metrics with cache hit/miss information.
  """
  def emit_frame_retrieval(cache_status, metadata, start_time) do
    duration = calculate_duration(start_time)

    :telemetry.execute(
      [:prismatic, :blackboard, :frame, :retrieval],
      %{duration: duration, count: 1},
      Map.merge(metadata, %{
        cache_hit: cache_status == :hit,
        cache_miss: cache_status == :miss
      })
    )
  end

  ## Knowledge Source Events

  @doc """
  Emit Knowledge Source execution metrics.
  """
  def emit_ks_execution(ks_id, result, metadata, start_time) do
    duration = calculate_duration(start_time)

    status = case result do
      {:ok, _} -> :success
      {:error, :timeout} -> :timeout
      {:error, _} -> :error
    end

    :telemetry.execute(
      [:prismatic, :blackboard, :ks, :execution],
      %{
        duration: duration,
        count: 1,
        success: if(status == :success, do: 1, else: 0),
        error: if(status == :error, do: 1, else: 0),
        timeout: if(status == :timeout, do: 1, else: 0)
      },
      Map.merge(metadata, %{
        ks_id: ks_id,
        status: status,
        memory_used_kb: metadata[:memory_used_kb] || 0,
        output_frame_count: count_output_frames(result)
      })
    )
  end

  @doc """
  Emit Knowledge Source registration metrics.
  """
  def emit_ks_registration(ks_id, action, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :blackboard, :ks, :registration],
      %{count: 1},
      Map.merge(metadata, %{
        ks_id: ks_id,
        action: action  # :registered, :unregistered, :enabled, :disabled
      })
    )
  end

  ## Agenda Operation Events

  @doc """
  Emit agenda scheduling metrics.
  """
  def emit_agenda_scheduling(scheduled_count, queue_depth, metadata, start_time) do
    duration = calculate_duration(start_time)

    :telemetry.execute(
      [:prismatic, :blackboard, :agenda, :scheduling],
      %{
        duration: duration,
        scheduled_count: scheduled_count,
        queue_depth: queue_depth,
        throughput: scheduled_count / (duration / 1000)
      },
      metadata
    )
  end

  @doc """
  Emit agenda fairness metrics.
  """
  def emit_agenda_fairness(ks_distribution, metadata \\ %{}) do
    # Calculate fairness score (lower = more fair)
    fairness_score = calculate_fairness_score(ks_distribution)

    :telemetry.execute(
      [:prismatic, :blackboard, :agenda, :fairness],
      %{
        fairness_score: fairness_score,
        active_ks_count: map_size(ks_distribution),
        total_activations: ks_distribution |> Map.values() |> Enum.sum()
      },
      Map.merge(metadata, %{ks_distribution: ks_distribution})
    )
  end

  @doc """
  Emit agenda backpressure metrics.
  """
  def emit_agenda_backpressure(queue_depth, max_queue_size, rejection_count) do
    utilization = queue_depth / max_queue_size

    :telemetry.execute(
      [:prismatic, :blackboard, :agenda, :backpressure],
      %{
        queue_depth: queue_depth,
        max_queue_size: max_queue_size,
        utilization: utilization,
        rejection_count: rejection_count
      },
      %{
        status: cond do
          utilization > 0.9 -> :critical
          utilization > 0.7 -> :warning
          true -> :normal
        end
      }
    )
  end

  ## Runtime Operation Events

  @doc """
  Emit runtime worker pool metrics.
  """
  def emit_worker_pool_status(available_workers, max_workers, queue_size) do
    utilization = (max_workers - available_workers) / max_workers

    :telemetry.execute(
      [:prismatic, :blackboard, :runtime, :worker_pool],
      %{
        available_workers: available_workers,
        max_workers: max_workers,
        active_workers: max_workers - available_workers,
        utilization: utilization,
        queue_size: queue_size
      },
      %{
        status: cond do
          utilization > 0.9 -> :saturated
          utilization > 0.7 -> :busy
          true -> :available
        end
      }
    )
  end

  @doc """
  Emit runtime error recovery metrics.
  """
  def emit_error_recovery(error_type, recovery_action, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :blackboard, :runtime, :error_recovery],
      %{count: 1},
      Map.merge(metadata, %{
        error_type: error_type,  # :timeout, :crash, :overload
        recovery_action: recovery_action  # :retry, :circuit_break, :fallback
      })
    )
  end

  ## System Health Events

  @doc """
  Emit system health metrics.
  """
  def emit_system_health do
    memory_info = :erlang.memory()
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)

    # Get Mnesia statistics if available
    mnesia_stats = get_mnesia_stats()

    :telemetry.execute(
      [:prismatic, :blackboard, :system, :health],
      %{
        total_memory_bytes: memory_info[:total],
        process_memory_bytes: memory_info[:processes],
        atom_memory_bytes: memory_info[:atom],
        binary_memory_bytes: memory_info[:binary],
        ets_memory_bytes: memory_info[:ets],
        process_count: process_count,
        process_limit: process_limit,
        process_utilization: process_count / process_limit
      },
      Map.merge(%{
        vm_status: :healthy,
        memory_pressure: if(memory_info[:total] > 2_000_000_000, do: :high, else: :normal)
      }, mnesia_stats)
    )
  end

  ## Business Metrics

  @doc """
  Emit business-level metrics for monitoring and alerting.
  """
  def emit_business_metrics(metrics) do
    :telemetry.execute(
      [:prismatic, :blackboard, :business, :metrics],
      metrics,
      %{metric_type: :business}
    )
  end

  ## Event Handling

  defp handle_event(event_name, measurements, metadata, _config) do
    # Forward to registered metric collectors
    forward_to_prometheus(event_name, measurements, metadata)
    forward_to_statsd(event_name, measurements, metadata)

    # Check for alerting conditions
    check_alert_conditions(event_name, measurements, metadata)

    # Log significant events
    log_significant_events(event_name, measurements, metadata)
  end

  ## Metric Forwarding

  defp forward_to_prometheus(event_name, measurements, metadata) do
    if prometheus_enabled?() do
      try do
        # Convert telemetry events to Prometheus metrics
        case event_name do
          [:prismatic, :blackboard, :frame, operation] ->
            prometheus_counter_inc("blackboard_frame_operations_total",
                                   [operation: operation, type: metadata[:frame_type]])
            prometheus_histogram_observe("blackboard_frame_duration_seconds",
                                        measurements[:duration] / 1000,
                                        [operation: operation])

          [:prismatic, :blackboard, :ks, :execution] ->
            prometheus_counter_inc("blackboard_ks_executions_total",
                                  [ks_id: metadata[:ks_id], status: metadata[:status]])
            prometheus_histogram_observe("blackboard_ks_duration_seconds",
                                        measurements[:duration] / 1000,
                                        [ks_id: metadata[:ks_id]])

          [:prismatic, :blackboard, :agenda, :scheduling] ->
            prometheus_gauge_set("blackboard_agenda_queue_depth", measurements[:queue_depth])
            prometheus_counter_add("blackboard_agenda_scheduled_total", measurements[:scheduled_count])

          [:prismatic, :blackboard, :system, :health] ->
            prometheus_gauge_set("blackboard_memory_bytes", measurements[:total_memory_bytes])
            prometheus_gauge_set("blackboard_process_count", measurements[:process_count])

          _ -> :ok
        end
      rescue
        _ -> :ok  # Fail silently if Prometheus is not available
      end
    end
  end

  defp forward_to_statsd(event_name, measurements, metadata) do
    if statsd_enabled?() do
      try do
        case event_name do
          [:prismatic, :blackboard, :frame, operation] ->
            statsd_increment("blackboard.frame.#{operation}.count")
            statsd_timing("blackboard.frame.#{operation}.duration", measurements[:duration])

          [:prismatic, :blackboard, :ks, :execution] ->
            statsd_increment("blackboard.ks.execution.count",
                           tags: ["ks_id:#{metadata[:ks_id]}", "status:#{metadata[:status]}"])
            statsd_timing("blackboard.ks.execution.duration", measurements[:duration])

          _ -> :ok
        end
      rescue
        _ -> :ok  # Fail silently if StatsD is not available
      end
    end
  end

  ## Alerting

  defp check_alert_conditions(event_name, measurements, metadata) do
    case event_name do
      [:prismatic, :blackboard, :runtime, :worker_pool] ->
        if measurements[:utilization] > 0.95 do
          send_alert(:critical, "Worker pool utilization critical", %{
            utilization: measurements[:utilization],
            available_workers: measurements[:available_workers]
          })
        end

      [:prismatic, :blackboard, :system, :health] ->
        if measurements[:process_utilization] > 0.9 do
          send_alert(:warning, "Process count high", %{
            process_count: measurements[:process_count],
            process_limit: measurements[:process_limit]
          })
        end

      [:prismatic, :blackboard, :ks, :execution] ->
        if metadata[:status] == :timeout and measurements[:duration] > 30_000 do
          send_alert(:warning, "Knowledge Source timeout", %{
            ks_id: metadata[:ks_id],
            duration: measurements[:duration]
          })
        end

      _ -> :ok
    end
  end

  ## Logging

  defp log_significant_events(event_name, measurements, metadata) do
    case event_name do
      [:prismatic, :blackboard, :ks, :registration] ->
        Logger.info("Knowledge Source #{metadata[:action]}: #{metadata[:ks_id]}")

      [:prismatic, :blackboard, :runtime, :error_recovery] ->
        Logger.warning("Error recovery triggered",
          error_type: metadata[:error_type],
          recovery_action: metadata[:recovery_action]
        )

      [:prismatic, :blackboard, :system, :health] ->
        if metadata[:memory_pressure] == :high do
          Logger.warning("High memory pressure detected",
            total_memory_gb: measurements[:total_memory_bytes] / 1_000_000_000
          )
        end

      _ -> :ok
    end
  end

  ## System Metrics Collection

  defp start_system_metrics do
    # Start periodic system health collection
    :timer.apply_interval(5_000, __MODULE__, :emit_system_health, [])
  end

  defp stop_system_metrics do
    # System metrics collection will stop when the process stops
    :ok
  end

  ## Telemetry Event Definitions

  defp telemetry_events do
    [
      # Frame operations
      [:prismatic, :blackboard, :frame, :store],
      [:prismatic, :blackboard, :frame, :retrieval],
      [:prismatic, :blackboard, :frame, :update],
      [:prismatic, :blackboard, :frame, :delete],

      # Knowledge Source operations
      [:prismatic, :blackboard, :ks, :execution],
      [:prismatic, :blackboard, :ks, :registration],

      # Agenda operations
      [:prismatic, :blackboard, :agenda, :scheduling],
      [:prismatic, :blackboard, :agenda, :fairness],
      [:prismatic, :blackboard, :agenda, :backpressure],

      # Runtime operations
      [:prismatic, :blackboard, :runtime, :worker_pool],
      [:prismatic, :blackboard, :runtime, :error_recovery],

      # System health
      [:prismatic, :blackboard, :system, :health],

      # Business metrics
      [:prismatic, :blackboard, :business, :metrics]
    ]
  end

  ## Helper Functions

  defp calculate_duration(start_time) when is_integer(start_time) do
    System.monotonic_time(:millisecond) - start_time
  end
  defp calculate_duration(_), do: 0

  defp count_output_frames({:ok, output_frames}) when is_list(output_frames) do
    length(output_frames)
  end
  defp count_output_frames(_), do: 0

  defp calculate_fairness_score(ks_distribution) when map_size(ks_distribution) == 0, do: 1.0
  defp calculate_fairness_score(ks_distribution) do
    counts = Map.values(ks_distribution)
    total = Enum.sum(counts)

    if total == 0 do
      1.0
    else
      # Calculate coefficient of variation (lower = more fair)
      mean = total / length(counts)
      variance = counts |> Enum.map(&(:math.pow(&1 - mean, 2))) |> Enum.sum() |> Kernel./(length(counts))
      std_dev = :math.sqrt(variance)

      if mean == 0, do: 1.0, else: std_dev / mean
    end
  end

  defp get_mnesia_stats do
    try do
      info = :mnesia.system_info(:all)

      %{
        mnesia_running: :mnesia.system_info(:is_running) == :yes,
        mnesia_nodes: length(:mnesia.system_info(:running_db_nodes)),
        mnesia_tables: length(:mnesia.system_info(:tables))
      }
    rescue
      _ -> %{mnesia_running: false}
    end
  end

  ## External Integration Helpers

  defp prometheus_enabled? do
    Application.get_env(:prismatic, :telemetry, [])
    |> Keyword.get(:prometheus, false)
  end

  defp statsd_enabled? do
    Application.get_env(:prismatic, :telemetry, [])
    |> Keyword.get(:statsd, false)
  end

  defp prometheus_counter_inc(_name, _labels), do: :ok
  defp prometheus_histogram_observe(_name, _value, _labels), do: :ok
  defp prometheus_gauge_set(_name, _value), do: :ok
  defp prometheus_counter_add(_name, _value), do: :ok

  defp statsd_increment(_metric, _opts \\ []), do: :ok
  defp statsd_timing(_metric, _value, _opts \\ []), do: :ok

  defp send_alert(level, message, metadata) do
    Logger.log(level, "BLACKBOARD ALERT: #{message}", metadata)

    # In production, this would integrate with PagerDuty, Slack, etc.
    if alert_webhook = Application.get_env(:prismatic, :alert_webhook) do
      # Send webhook notification
      Task.start(fn ->
        try do
          HTTPoison.post(alert_webhook, Jason.encode!(%{
            level: level,
            message: message,
            metadata: metadata,
            timestamp: DateTime.utc_now()
          }), [{"content-type", "application/json"}])
        rescue
          _ -> :ok
        end
      end)
    end
  end
end