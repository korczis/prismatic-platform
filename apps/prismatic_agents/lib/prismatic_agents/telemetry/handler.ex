defmodule PrismaticAgents.Telemetry.Handler do
  @moduledoc """
  Telemetry event handler for Prismatic Agents.

  Attaches handlers to telemetry events and routes them to appropriate
  collectors for metrics aggregation and observability.

  ## Handled Events

  ### Agent Lifecycle
  - `[:prismatic_agents, :agent, :started]` - Agent process started
  - `[:prismatic_agents, :agent, :stopped]` - Agent process stopped
  - `[:prismatic_agents, :agent, :registered]` - Agent registered in Registry
  - `[:prismatic_agents, :agent, :unregistered]` - Agent unregistered

  ### Task Execution
  - `[:prismatic_agents, :task, :start]` - Task execution begins
  - `[:prismatic_agents, :task, :executed]` - Task completed successfully
  - `[:prismatic_agents, :task, :failed]` - Task execution failed
  - `[:prismatic_agents, :task, :completed]` - Task completion (any status)

  ### Health Monitoring
  - `[:prismatic_agents, :heartbeat]` - Agent heartbeat received
  - `[:prismatic_agents, :health_check]` - Health check performed

  ## Usage

      # Attach all handlers (called during application startup)
      PrismaticAgents.Telemetry.Handler.attach()

      # Detach handlers (for testing or cleanup)
      PrismaticAgents.Telemetry.Handler.detach()
  """

  require Logger

  @handler_id "prismatic-agents-telemetry-handler"

  @agent_lifecycle_events [
    [:prismatic_agents, :agent, :started],
    [:prismatic_agents, :agent, :stopped],
    [:prismatic_agents, :agent, :registered],
    [:prismatic_agents, :agent, :unregistered]
  ]

  @task_execution_events [
    [:prismatic_agents, :task, :start],
    [:prismatic_agents, :task, :executed],
    [:prismatic_agents, :task, :failed],
    [:prismatic_agents, :task, :completed]
  ]

  @health_events [
    [:prismatic_agents, :heartbeat],
    [:prismatic_agents, :health_check],
    [:prismatic_agents, :health_check, :timeout],
    [:prismatic_agents, :health_check, :exception],
    [:prismatic_agents, :health_check, :exit]
  ]

  @doc """
  Attaches all telemetry event handlers.

  Should be called during application startup to enable metrics collection.

  ## Examples

      iex> PrismaticAgents.Telemetry.Handler.attach()
      :ok
  """
  @spec attach() :: :ok
  def attach do
    all_events = @agent_lifecycle_events ++ @task_execution_events ++ @health_events

    :telemetry.attach_many(
      @handler_id,
      all_events,
      &handle_event/4,
      %{collector: PrismaticAgents.Telemetry.MetricsCollector}
    )

    Logger.info("Telemetry handlers attached for #{length(all_events)} events")
    :ok
  end

  @doc """
  Detaches all telemetry event handlers.

  Useful for testing or graceful shutdown.

  ## Examples

      iex> PrismaticAgents.Telemetry.Handler.detach()
      :ok
  """
  @spec detach() :: :ok
  def detach do
    :telemetry.detach(@handler_id)
    Logger.info("Telemetry handlers detached")
    :ok
  end

  @doc """
  Checks if handlers are currently attached.

  ## Examples

      iex> PrismaticAgents.Telemetry.Handler.attached?()
      true
  """
  @spec attached?() :: boolean()
  def attached? do
    handlers = :telemetry.list_handlers([:prismatic_agents, :agent, :started])
    Enum.any?(handlers, fn %{id: id} -> id == @handler_id end)
  end

  @doc false
  @spec handle_event([atom()], map(), map(), map()) :: :ok
  def handle_event(event, measurements, metadata, config) do
    collector = Map.get(config, :collector, PrismaticAgents.Telemetry.MetricsCollector)
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    case event do
      [:prismatic_agents, :agent, :started] ->
        handle_agent_started(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :agent, :stopped] ->
        handle_agent_stopped(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :agent, :registered] ->
        handle_agent_registered(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :agent, :unregistered] ->
        handle_agent_unregistered(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :task, :start] ->
        handle_task_start(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :task, :executed] ->
        handle_task_executed(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :task, :failed] ->
        handle_task_failed(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :task, :completed] ->
        handle_task_completed(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :heartbeat] ->
        handle_heartbeat(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :health_check] ->
        handle_health_check(measurements, metadata, collector, timestamp)

      [:prismatic_agents, :health_check, type] when type in [:timeout, :exception, :exit] ->
        handle_health_check_error(type, measurements, metadata, collector, timestamp)

      _ ->
        Logger.debug("Unhandled telemetry event: #{inspect(event)}")
    end

    :ok
  end

  # Agent Lifecycle Handlers

  defp handle_agent_started(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    agent_type = Map.get(metadata, :type, "unknown")

    record_metric(collector, %{
      event: :agent_started,
      agent_id: agent_id,
      agent_type: agent_type,
      count: Map.get(measurements, :count, 1),
      timestamp: timestamp
    })

    Logger.debug("[Telemetry] Agent started: #{agent_id} (#{agent_type})")
  end

  defp handle_agent_stopped(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    reason = Map.get(metadata, :reason, :unknown)

    record_metric(collector, %{
      event: :agent_stopped,
      agent_id: agent_id,
      reason: reason,
      count: Map.get(measurements, :count, 1),
      timestamp: timestamp
    })

    Logger.debug("[Telemetry] Agent stopped: #{agent_id} (reason: #{inspect(reason)})")
  end

  defp handle_agent_registered(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    agent_type = Map.get(metadata, :type, "unknown")

    record_metric(collector, %{
      event: :agent_registered,
      agent_id: agent_id,
      agent_type: agent_type,
      count: Map.get(measurements, :count, 1),
      timestamp: timestamp
    })
  end

  defp handle_agent_unregistered(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")

    record_metric(collector, %{
      event: :agent_unregistered,
      agent_id: agent_id,
      count: Map.get(measurements, :count, 1),
      timestamp: timestamp
    })
  end

  # Task Execution Handlers

  defp handle_task_start(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    task_type = Map.get(metadata, :task_type, "unknown")

    record_metric(collector, %{
      event: :task_start,
      agent_id: agent_id,
      task_type: task_type,
      system_time: Map.get(measurements, :system_time, System.system_time()),
      timestamp: timestamp
    })
  end

  defp handle_task_executed(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    task_type = Map.get(metadata, :task_type, "unknown")
    duration = Map.get(measurements, :duration, 0)

    record_metric(collector, %{
      event: :task_executed,
      agent_id: agent_id,
      task_type: task_type,
      duration_ms: duration,
      status: :success,
      timestamp: timestamp
    })

    Logger.debug("[Telemetry] Task executed: #{agent_id}/#{task_type} in #{duration}ms")
  end

  defp handle_task_failed(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    task_type = Map.get(metadata, :task_type, "unknown")
    duration = Map.get(measurements, :duration, 0)

    record_metric(collector, %{
      event: :task_failed,
      agent_id: agent_id,
      task_type: task_type,
      duration_ms: duration,
      status: :error,
      timestamp: timestamp
    })

    Logger.warning("[Telemetry] Task failed: #{agent_id}/#{task_type} after #{duration}ms")
  end

  defp handle_task_completed(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    duration = Map.get(measurements, :duration, 0)
    status = Map.get(metadata, :status, :unknown)

    record_metric(collector, %{
      event: :task_completed,
      agent_id: agent_id,
      duration_ms: duration,
      status: status,
      timestamp: timestamp
    })
  end

  # Health Monitoring Handlers

  defp handle_heartbeat(measurements, metadata, collector, timestamp) do
    agent_id = Map.get(metadata, :agent_id, "unknown")
    status = Map.get(metadata, :status, :unknown)

    record_metric(collector, %{
      event: :heartbeat,
      agent_id: agent_id,
      agent_status: status,
      count: Map.get(measurements, :count, 1),
      timestamp: timestamp
    })
  end

  defp handle_health_check(measurements, metadata, collector, timestamp) do
    total = Map.get(measurements, :total_agents, 0)
    unhealthy = Map.get(measurements, :unhealthy_count, 0)
    stale = Map.get(measurements, :stale_count, 0)

    record_metric(collector, %{
      event: :health_check,
      total_agents: total,
      unhealthy_count: unhealthy,
      stale_count: stale,
      healthy_count: total - unhealthy - stale,
      timestamp: timestamp,
      metadata: metadata
    })
  end

  defp handle_health_check_error(error_type, measurements, metadata, collector, timestamp) do
    agent_id = Map.get(measurements, :agent_id, "unknown")

    record_metric(collector, %{
      event: :health_check_error,
      error_type: error_type,
      agent_id: agent_id,
      module: Map.get(measurements, :module),
      function: Map.get(measurements, :function),
      timestamp: timestamp,
      metadata: metadata
    })

    Logger.error("[Telemetry] Health check #{error_type} for agent: #{agent_id}")
  end

  # Helper to record metrics

  defp record_metric(collector, metric) do
    if Process.whereis(collector) do
      GenServer.cast(collector, {:record, metric})
    else
      # Collector not running, just log
      Logger.debug("[Telemetry] Metric recorded (no collector): #{inspect(metric.event)}")
    end
  end
end
