defmodule PrismaticAgents.Telemetry do
  @moduledoc """
  Telemetry integration for Prismatic Agents.

  Provides instrumentation and metrics collection for agent lifecycle events,
  task execution, and performance monitoring. Integrates with Phoenix Telemetry
  for observability across the platform.

  ## Event Types

  ### Agent Lifecycle Events
  - `[:prismatic_agents, :agent, :started]` - Agent initialization complete
  - `[:prismatic_agents, :agent, :stopped]` - Agent shutdown

  ### Task Execution Events
  - `[:prismatic_agents, :task, :start]` - Task execution begins
  - `[:prismatic_agents, :task, :stop]` - Task execution completes
  - `[:prismatic_agents, :task, :exception]` - Task execution failed

  ### Performance Events
  - `[:prismatic_agents, :metrics, :collected]` - Performance metrics gathered

  ## Usage

      # Record agent startup
      Telemetry.agent_started("osint-specialist")

      # Execute task with telemetry span
      Telemetry.span([:agent, :task, :execute], metadata, fn ->
        # Task execution logic
        {:ok, result}
      end)

      # Record task completion
      Telemetry.task_completed("agent-id", duration_ms, :success)

  ## Metrics

  This module tracks:
  - Agent count (active, idle, busy)
  - Task execution duration (p50, p95, p99)
  - Task success/failure rates
  - Resource utilization per agent
  """

  require Logger

  @type agent_id :: String.t() | atom()
  @type duration :: non_neg_integer()
  @type status :: :success | :error | :timeout
  @type event_metadata :: map()

  ## Agent Lifecycle

  @doc """
  Records agent startup event.

  Emits telemetry event: `[:prismatic_agents, :agent, :started]`

  ## Examples

      iex> Telemetry.agent_started("osint-specialist")
      :ok
  """
  @spec agent_started(agent_id()) :: :ok
  def agent_started(agent_id) do
    :telemetry.execute(
      [:prismatic_agents, :agent, :started],
      %{count: 1, timestamp: System.system_time()},
      %{agent_id: normalize_agent_id(agent_id)}
    )

    Logger.info("Agent started: #{agent_id}")
    :ok
  end

  @doc """
  Records agent shutdown event.

  Emits telemetry event: `[:prismatic_agents, :agent, :stopped]`

  ## Examples

      iex> Telemetry.agent_stopped("osint-specialist", :normal)
      :ok
  """
  @spec agent_stopped(agent_id(), term()) :: :ok
  def agent_stopped(agent_id, reason) do
    :telemetry.execute(
      [:prismatic_agents, :agent, :stopped],
      %{count: 1, timestamp: System.system_time()},
      %{agent_id: normalize_agent_id(agent_id), reason: reason}
    )

    Logger.info("Agent stopped: #{agent_id}, reason: #{inspect(reason)}")
    :ok
  end

  ## Task Execution

  @doc """
  Records task completion event.

  Emits telemetry event: `[:prismatic_agents, :task, :completed]`

  ## Parameters

  - `agent_id` - Agent identifier
  - `duration` - Task execution duration in milliseconds
  - `status` - Task status (`:success`, `:error`, `:timeout`)

  ## Examples

      iex> Telemetry.task_completed("agent-id", 1523, :success)
      :ok
  """
  @spec task_completed(agent_id(), duration(), status()) :: :ok
  def task_completed(agent_id, duration, status) do
    :telemetry.execute(
      [:prismatic_agents, :task, :completed],
      %{duration: duration, count: 1},
      %{agent_id: normalize_agent_id(agent_id), status: status}
    )

    :ok
  end

  @doc """
  Executes a function within a telemetry span.

  Records start and stop events with automatic timing. Handles exceptions
  and records them as telemetry events.

  ## Parameters

  - `event_prefix` - Event name components (e.g., `[:agent, :task, :execute]`)
  - `metadata` - Event metadata map
  - `fun` - Function to execute within the span

  ## Returns

  The result of the function execution.

  ## Examples

      iex> Telemetry.span([:agent, :task, :execute], %{agent_id: "test"}, fn ->
      ...>   {:ok, "result"}
      ...> end)
      {:ok, "result"}
  """
  @spec span([atom()], event_metadata(), (-> term())) :: term()
  def span(event_prefix, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()

    # Emit start event
    :telemetry.execute(
      event_prefix ++ [:start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time

      # Emit stop event
      :telemetry.execute(
        event_prefix ++ [:stop],
        %{duration: duration},
        metadata
      )

      result
    rescue
      error ->
        duration = System.monotonic_time() - start_time

        # Emit exception event
        :telemetry.execute(
          event_prefix ++ [:exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            reason: error,
            stacktrace: __STACKTRACE__
          })
        )

        reraise error, __STACKTRACE__
    end
  end

  ## Metrics Collection

  @doc """
  Retrieves performance metrics for a specific agent.

  Returns a map containing:
  - `task_count` - Total tasks executed
  - `total_duration` - Cumulative execution time
  - `avg_duration` - Average task duration
  - `success_rate` - Ratio of successful tasks
  - `error_count` - Number of failed tasks

  ## Examples

      iex> Telemetry.get_agent_metrics("osint-specialist")
      %{
        task_count: 42,
        total_duration: 125_000,
        avg_duration: 2976.19,
        success_rate: 0.952,
        error_count: 2
      }
  """
  @spec get_agent_metrics(agent_id()) :: map()
  def get_agent_metrics(agent_id) do
    # TODO(PLAT-12083): Implement metrics storage and retrieval [priority:low]
    # For now, return stub data
    %{
      agent_id: normalize_agent_id(agent_id),
      task_count: 0,
      total_duration: 0,
      avg_duration: 0.0,
      success_rate: 1.0,
      error_count: 0,
      last_task_at: nil,
      status: :active,
      uptime: 0
    }
  end

  @doc """
  Retrieves system-wide performance metrics.

  Returns aggregated metrics across all agents.

  ## Examples

      iex> Telemetry.get_system_metrics()
      %{
        total_agents: 105,
        active_agents: 98,
        total_tasks: 15_234,
        avg_task_duration: 2968.42
      }
  """
  @spec get_system_metrics() :: map()
  def get_system_metrics do
    # TODO(PLAT-12084): Implement system-wide metrics aggregation [priority:low]
    %{
      total_agents: 0,
      active_agents: 0,
      idle_agents: 0,
      busy_agents: 0,
      total_tasks: 0,
      avg_task_duration: 0.0,
      success_rate: 1.0,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  ## Private Functions

  @spec normalize_agent_id(agent_id()) :: String.t()
  defp normalize_agent_id(agent_id) when is_atom(agent_id) do
    Atom.to_string(agent_id)
  end

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
  end

  defp normalize_agent_id(agent_id) do
    inspect(agent_id)
  end
end
