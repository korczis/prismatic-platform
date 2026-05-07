defmodule PrismaticLabs.Telemetry do
  @moduledoc """
  Telemetry integration for Prismatic Labs metrics and monitoring.

  Emits telemetry events for:
  - Session lifecycle (created, terminated)
  - Execution metrics (completed, failed, duration)
  - Resource usage (memory, CPU, limits)
  - System health (process count, performance)
  """

  use GenServer
  require Logger

  @telemetry_prefix [:prismatic_labs]

  # Client API

  @doc """
  Emits a telemetry event with standardized prefix.
  """
  @spec emit(atom(), map(), map()) :: :ok
  def emit(event_name, measurements, metadata \\ %{}) do
    full_event_name = @telemetry_prefix ++ [event_name]

    :telemetry.execute(full_event_name, measurements, metadata)
  end

  @doc """
  Gets current metrics summary.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  # GenServer implementation

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    # Set up telemetry event handlers
    setup_telemetry_handlers()

    # Schedule periodic metrics collection
    Process.send_after(self(), :collect_metrics, 5_000)

    state = %{
      session_count: 0,
      total_executions: 0,
      active_sessions: 0,
      resource_warnings: 0,
      limit_violations: 0,
      last_metrics_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    current_metrics = %{
      session_count: state.session_count,
      total_executions: state.total_executions,
      active_sessions: get_active_session_count(),
      resource_warnings: state.resource_warnings,
      limit_violations: state.limit_violations,
      uptime_ms: get_uptime_ms(),
      last_updated: state.last_metrics_at
    }

    {:reply, current_metrics, state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    # Collect and emit periodic metrics
    active_sessions = get_active_session_count()
    resource_usage = get_system_resource_usage()

    emit(:system_metrics, %{
      active_sessions: active_sessions,
      memory_usage_bytes: resource_usage.memory_bytes,
      cpu_usage_percent: resource_usage.cpu_percent
    })

    new_state = %{state | last_metrics_at: DateTime.utc_now()}

    # Schedule next collection
    Process.send_after(self(), :collect_metrics, 5_000)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    new_state = update_metrics_from_event(event_name, measurements, metadata, state)
    {:noreply, new_state}
  end

  # Private functions

  defp setup_telemetry_handlers do
    # Session events
    :telemetry.attach(
      "labs-session-created",
      @telemetry_prefix ++ [:session_created],
      &__MODULE__.handle_session_created/4,
      nil
    )

    :telemetry.attach(
      "labs-session-terminated",
      @telemetry_prefix ++ [:session_terminated],
      &__MODULE__.handle_session_terminated/4,
      nil
    )

    # Execution events
    :telemetry.attach(
      "labs-execution-completed",
      @telemetry_prefix ++ [:execution_completed],
      &__MODULE__.handle_execution_completed/4,
      nil
    )

    # Resource events
    :telemetry.attach(
      "labs-resource-warning",
      @telemetry_prefix ++ [:resource_warning],
      &__MODULE__.handle_resource_warning/4,
      nil
    )

    :telemetry.attach(
      "labs-resource-limit-exceeded",
      @telemetry_prefix ++ [:resource_limit_exceeded],
      &__MODULE__.handle_resource_limit_exceeded/4,
      nil
    )

    # Sandbox events
    :telemetry.attach(
      "labs-sandbox-created",
      @telemetry_prefix ++ [:sandbox_created],
      &__MODULE__.handle_sandbox_created/4,
      nil
    )

    :telemetry.attach(
      "labs-sandbox-terminated",
      @telemetry_prefix ++ [:sandbox_terminated],
      &__MODULE__.handle_sandbox_terminated/4,
      nil
    )
  end

  # Telemetry event handlers

  @doc false
  def handle_session_created(_event_name, _measurements, metadata, _config) do
    Logger.info("Session created: #{metadata.session_id} (#{metadata.lab_type})")

    send(__MODULE__, {:telemetry_event, :session_created, %{count: 1}, metadata})
  end

  @doc false
  def handle_session_terminated(_event_name, measurements, metadata, _config) do
    Logger.info(
      "Session terminated: #{metadata.session_id} (#{metadata.reason}) after #{measurements.duration_ms}ms"
    )

    send(__MODULE__, {:telemetry_event, :session_terminated, measurements, metadata})
  end

  @doc false
  def handle_execution_completed(_event_name, measurements, metadata, _config) do
    Logger.debug(
      "Execution completed: #{metadata.execution_id} (#{metadata.execution_type}) in #{measurements.duration_ms}ms"
    )

    send(__MODULE__, {:telemetry_event, :execution_completed, measurements, metadata})
  end

  @doc false
  def handle_resource_warning(_event_name, measurements, metadata, _config) do
    Logger.warning(
      "Resource warning for PID #{inspect(metadata.pid)}: #{metadata.limit_type} at #{round(measurements.usage_percentage * 100)}%"
    )

    send(__MODULE__, {:telemetry_event, :resource_warning, measurements, metadata})
  end

  @doc false
  def handle_resource_limit_exceeded(_event_name, measurements, metadata, _config) do
    Logger.error(
      "Resource limit exceeded for PID #{inspect(metadata.pid)}: #{metadata.limit_type} (#{measurements.usage} >= #{measurements.limit})"
    )

    send(__MODULE__, {:telemetry_event, :resource_limit_exceeded, measurements, metadata})
  end

  @doc false
  def handle_sandbox_created(_event_name, _measurements, metadata, _config) do
    Logger.debug("Sandbox created for session #{metadata.session_id} (#{metadata.lab_type})")
  end

  @doc false
  def handle_sandbox_terminated(_event_name, measurements, metadata, _config) do
    Logger.debug(
      "Sandbox terminated for session #{metadata.session_id} (#{metadata.reason}) after #{measurements.duration_ms}ms"
    )
  end

  # Metrics update functions

  defp update_metrics_from_event(event_name, _measurements, _metadata, state) do
    case event_name do
      :session_created ->
        %{state | session_count: state.session_count + 1}

      :execution_completed ->
        %{state | total_executions: state.total_executions + 1}

      :resource_warning ->
        %{state | resource_warnings: state.resource_warnings + 1}

      :resource_limit_exceeded ->
        %{state | limit_violations: state.limit_violations + 1}

      _ ->
        state
    end
  end

  # Helper functions

  defp get_active_session_count do
    try do
      PrismaticLabs.SessionManager.list_active_sessions()
      |> length()
    rescue
      _ -> 0
    end
  end

  defp get_system_resource_usage do
    memory_info = :erlang.memory()

    %{
      memory_bytes: Keyword.get(memory_info, :total, 0),
      cpu_percent: get_cpu_usage()
    }
  end

  defp get_cpu_usage do
    # Simple CPU usage estimation
    # In production, this would use more sophisticated monitoring
    case :cpu_sup.avg1() do
      {:ok, avg1} -> avg1 / 256.0 * 100.0
      _ -> 0.0
    end
  rescue
    _ -> 0.0
  end

  defp get_uptime_ms do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_ms
  end
end
