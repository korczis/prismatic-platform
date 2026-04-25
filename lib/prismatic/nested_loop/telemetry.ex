defmodule Prismatic.NestedLoop.Telemetry do
  @moduledoc """
  Unified telemetry for nested loop operations across all domains

  Provides comprehensive monitoring and metrics for:
  - Six Nested Loops (psychological transformations)
  - Nested Persona Loops (intelligence operations)
  - Technical recursive processing

  ## Telemetry Events

  All events are emitted under `[:prismatic, :nested_loop, ...]`:

  - `[:prismatic, :nested_loop, :execution, :start]`
  - `[:prismatic, :nested_loop, :execution, :stop]`
  - `[:prismatic, :nested_loop, :execution, :exception]`
  - `[:prismatic, :nested_loop, :level, :enter]`
  - `[:prismatic, :nested_loop, :level, :exit]`
  - `[:prismatic, :nested_loop, :circuit_breaker, :open]`
  - `[:prismatic, :nested_loop, :circuit_breaker, :close]`

  ## Measurements

  - `:duration` - Execution time in microseconds
  - `:depth` - Current nesting depth
  - `:levels_completed` - Number of levels successfully completed
  - `:memory_usage` - Memory consumption during execution
  - `:confidence` - Confidence level (for epistemic nested loops)

  ## Metadata

  - `:domain` - Which domain (psychological, operational, technical)
  - `:level_name` - Name/identifier of the current level
  - `:execution_id` - Unique identifier for this execution
  - `:total_levels` - Total number of levels in the workflow
  """

  require Logger

  @doc """
  Emit a telemetry event with measurements and metadata
  """
  def emit(event_name, measurements \\ %{}, metadata \\ %{}) do
    full_event = [:prismatic, :nested_loop | normalize_event_name(event_name)]

    # Add standard measurements
    enriched_measurements = measurements
    |> Map.put_new(:timestamp, System.monotonic_time(:microsecond))
    |> Map.put_new(:system_time, System.system_time(:microsecond))

    # Add standard metadata
    enriched_metadata = metadata
    |> Map.put_new(:node, Node.self())
    |> Map.put_new(:pid, self())
    |> detect_domain()
    |> generate_execution_id()

    # Emit the event
    :telemetry.execute(full_event, enriched_measurements, enriched_metadata)

    # Log significant events
    log_event(event_name, enriched_measurements, enriched_metadata)
  end

  @doc """
  Start execution telemetry with automatic duration tracking
  """
  def start_execution(metadata \\ %{}) do
    execution_id = generate_execution_id(metadata)
    start_time = System.monotonic_time(:microsecond)

    metadata = Map.put(metadata, :execution_id, execution_id)

    emit(:execution_start, %{start_time: start_time}, metadata)

    {execution_id, start_time}
  end

  @doc """
  Stop execution telemetry and emit duration
  """
  def stop_execution({execution_id, start_time}, metadata \\ %{}) do
    stop_time = System.monotonic_time(:microsecond)
    duration = stop_time - start_time

    metadata = metadata
    |> Map.put(:execution_id, execution_id)

    emit(:execution_stop, %{
      duration: duration,
      start_time: start_time,
      stop_time: stop_time
    }, metadata)

    duration
  end

  @doc """
  Emit exception telemetry
  """
  def exception(exception, stacktrace, metadata \\ %{}) do
    measurements = %{
      exception_class: exception.__struct__,
      stacktrace_depth: length(stacktrace)
    }

    metadata = metadata
    |> Map.put(:exception, exception)
    |> Map.put(:stacktrace, stacktrace)

    emit(:execution_exception, measurements, metadata)
  end

  @doc """
  Monitor nested loop metrics and emit periodic updates.
  Uses non-blocking message-based scheduling instead of Process.sleep.
  """
  def monitor_metrics(pid, execution_id) do
    monitor_pid = spawn_link(fn ->
      # Enter receive loop for message-based scheduling
      receive_monitor_loop()
    end)

    # Start the first monitoring cycle
    send(monitor_pid, {:monitor_next, pid, execution_id, 0})
    monitor_pid
  end

  defp receive_monitor_loop do
    receive do
      {:monitor_next, pid, execution_id, interval_count} ->
        monitor_iteration(pid, execution_id, interval_count)
        receive_monitor_loop()

      :stop ->
        :ok
    end
  end

  defp monitor_iteration(pid, execution_id, interval_count) do
    if Process.alive?(pid) do
      # Collect process metrics
      process_info = Process.info(pid, [
        :memory,
        :stack_size,
        :heap_size,
        :reductions,
        :message_queue_len
      ])

      if process_info do
        measurements = %{
          memory_usage: Keyword.get(process_info, :memory, 0),
          stack_size: Keyword.get(process_info, :stack_size, 0),
          heap_size: Keyword.get(process_info, :heap_size, 0),
          reductions: Keyword.get(process_info, :reductions, 0),
          message_queue_length: Keyword.get(process_info, :message_queue_len, 0),
          interval_count: interval_count
        }

        emit(:metrics_update, measurements, %{
          execution_id: execution_id,
          monitored_pid: pid
        })

        # Alert on concerning metrics
        check_resource_alerts(measurements, execution_id)
      end

      # Schedule next monitoring cycle (non-blocking)
      Process.send_after(self(), {:monitor_next, pid, execution_id, interval_count + 1}, 1000)
    else
      # Process ended
      emit(:monitoring_stopped, %{intervals_monitored: interval_count}, %{
        execution_id: execution_id,
        monitored_pid: pid
      })
    end
  end

  @doc """
  Attach default telemetry handlers for logging and metrics
  """
  def attach_default_handlers do
    # Attach handlers for different event types
    events = [
      [:prismatic, :nested_loop, :execution, :start],
      [:prismatic, :nested_loop, :execution, :stop],
      [:prismatic, :nested_loop, :execution, :exception],
      [:prismatic, :nested_loop, :level, :enter],
      [:prismatic, :nested_loop, :level, :exit],
      [:prismatic, :nested_loop, :circuit_breaker, :open],
      [:prismatic, :nested_loop, :circuit_breaker, :close]
    ]

    Enum.each(events, fn event ->
      :telemetry.attach(
        "prismatic-nested-loop-#{Enum.join(event, "-")}",
        event,
        &__MODULE__.handle_telemetry_event/4,
        %{}
      )
    end)
  end

  # Private functions

  defp normalize_event_name(event) when is_atom(event) do
    [event]
  end

  defp normalize_event_name(event) when is_list(event) do
    event
  end

  defp normalize_event_name(event) when is_binary(event) do
    [String.to_existing_atom(event)]
  end

  defp detect_domain(metadata) do
    domain = cond do
      Map.has_key?(metadata, :six_nested_loops) -> :psychological
      Map.has_key?(metadata, :persona_loop) -> :operational
      Map.has_key?(metadata, :recursive_processing) -> :technical

      # Detect from level names or context
      level_name = Map.get(metadata, :level_name, "")
      String.contains?(to_string(level_name), "persona") -> :operational
      String.contains?(to_string(level_name), "transform") -> :psychological
      true -> :technical
    end

    Map.put(metadata, :domain, domain)
  end

  defp generate_execution_id(metadata \\ %{}) do
    case Map.get(metadata, :execution_id) do
      nil ->
        :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
      existing ->
        existing
    end
  end

  defp check_resource_alerts(measurements, execution_id) do
    %{
      memory_usage: memory,
      stack_size: stack_size,
      message_queue_length: queue_len
    } = measurements

    # Alert thresholds (configurable in production)
    cond do
      memory > 100 * 1024 * 1024 -> # > 100MB
        emit(:resource_alert, %{alert_type: :high_memory}, %{
          execution_id: execution_id,
          memory_usage: memory
        })

      stack_size > 50_000 -> # Large stack suggests deep nesting
        emit(:resource_alert, %{alert_type: :deep_nesting}, %{
          execution_id: execution_id,
          stack_size: stack_size
        })

      queue_len > 1000 -> # Message queue backup
        emit(:resource_alert, %{alert_type: :message_backup}, %{
          execution_id: execution_id,
          message_queue_length: queue_len
        })

      true ->
        :ok
    end
  end

  defp log_event(event_name, measurements, metadata) do
    case event_name do
      :execution_start ->
        Logger.info("Starting nested loop execution (#{metadata[:execution_id]}) - Domain: #{metadata[:domain]}")

      :execution_stop ->
        duration_ms = measurements[:duration] / 1000
        Logger.info("Completed nested loop execution (#{metadata[:execution_id]}) in #{duration_ms}ms")

      :execution_exception ->
        Logger.error("Nested loop execution failed (#{metadata[:execution_id]}): #{inspect(metadata[:exception])}")

      :level_enter ->
        Logger.debug("Entering level #{metadata[:level_name]} at depth #{measurements[:depth]}")

      :level_exit ->
        success = Map.get(metadata, :success, true)
        status = if success, do: "successfully", else: "with error"
        Logger.debug("Exited level #{metadata[:level_name]} #{status}")

      :circuit_breaker_open ->
        Logger.warning("Circuit breaker opened for nested loop execution")

      :circuit_breaker_close ->
        Logger.info("Circuit breaker closed - nested loop execution resuming")

      :resource_alert ->
        alert_type = measurements[:alert_type]
        Logger.warning("Resource alert (#{alert_type}) for execution #{metadata[:execution_id]}")

      _other ->
        # Don't log debug-level events by default
        :ok
    end
  end

  @doc false
  def handle_telemetry_event(event, measurements, metadata, _config) do
    # This is called by the attached telemetry handlers
    # Could integrate with external monitoring systems here
    # For now, just ensure events are properly processed

    case event do
      [:prismatic, :nested_loop, :resource_alert] ->
        # Could send alerts to monitoring system
        :ok

      [:prismatic, :nested_loop, :execution, :exception] ->
        # Could report errors to error tracking service
        :ok

      _other ->
        :ok
    end
  end
end
