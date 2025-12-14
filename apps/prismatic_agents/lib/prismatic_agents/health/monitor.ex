defmodule PrismaticAgents.Health.Monitor do
  @moduledoc """
  System-wide health monitoring for the agent system.

  Provides:
  - Periodic health checks for all registered agents
  - Automatic unhealthy agent detection
  - System-wide health aggregation
  - Performance metrics collection
  - Alerting for critical issues

  ## Health Check Intervals

  - Agent health checks: Every 60 seconds
  - Stale agent detection: 90 seconds without heartbeat
  - System metrics collection: Every 30 seconds

  ## Health Statuses

  - `:healthy` - Agent responding normally, good performance
  - `:degraded` - Agent responding but with performance issues
  - `:unhealthy` - Agent not responding or critical errors
  - `:stale` - Agent hasn't sent heartbeat in > 90 seconds

  ## Examples

      # Get system-wide health
      {:ok, health} = Monitor.system_health()

      # Get performance metrics
      {:ok, perf} = Monitor.system_performance()

      # Check specific agent
      {:ok, agent_health} = Monitor.check_agent("osint_specialist")
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Registry

  @health_check_interval :timer.seconds(60)
  @metrics_collection_interval :timer.seconds(30)
  @stale_threshold :timer.seconds(90)

  ## Client API

  @doc """
  Starts the Health Monitor process.
  """
  @spec start_link(any()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @doc """
  Exposes a /healthz endpoint for external monitoring.
  Returns a summary of system health, including status, unhealthy agents, and degraded agents.
  """
  @spec healthz_summary() :: term()
  def healthz_summary do
    {:ok, health} = system_health()
    %{
      status: Map.get(health, :overall_status),
      unhealthy_agents: Map.get(health, :unhealthy_agent_ids),
      degraded_agents: Map.get(Map.get(health, :log_context, %{}), :degraded_agents, []),
      last_health_check: Map.get(health, :last_health_check),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Gets system-wide health status.

  ## Examples

      # Get system health status
      {:ok, health} = PrismaticAgents.Health.Monitor.system_health()
      # health.total_agents is an integer

  """
  @spec system_health() :: {:ok, map()}
  def system_health do
    GenServer.call(__MODULE__, :system_health, 30_000)
  end

  @doc """
  Gets system-wide performance metrics.

  ## Examples

      iex> {:ok, perf} = Monitor.system_performance()
      iex> perf.total_tasks_executed
      1000
  """
  @spec system_performance() :: {:ok, map()}
  def system_performance do
    GenServer.call(__MODULE__, :system_performance, 30_000)
  end

  @doc """
  Checks health of a specific agent.

  ## Examples

      iex> {:ok, health} = Monitor.check_agent("osint_specialist")
      iex> health.status
      :healthy
  """
  @spec check_agent(String.t()) :: {:ok, map()} | {:error, term()}
  def check_agent(agent_id) do
    GenServer.call(__MODULE__, {:check_agent, agent_id}, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(:ok) do
    Logger.info("Health Monitor started")

    state = %{
      last_health_check: nil,
      last_metrics_collection: nil,
      unhealthy_agents: MapSet.new(),
      stale_agents: MapSet.new(),
      system_metrics_history: []
    }

    # Schedule periodic tasks
    schedule_health_check()
    schedule_metrics_collection()

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :health_monitor, :started],
      %{count: 1},
      %{}
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:system_health, _from, state) do
    health = collect_system_health(state)
    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:system_performance, _from, state) do
    performance = collect_system_performance()
    {:reply, {:ok, performance}, state}
  end

  @impl true
  def handle_call({:check_agent, agent_id}, _from, state) do
    result =
      case Registry.get_agent_metadata(agent_id) do
        {:ok, metadata} ->
          health = check_agent_health(metadata)
          {:ok, health}

        {:error, :not_found} ->
          {:error, :agent_not_found}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_info(:perform_health_check, state) do
    Logger.debug("Performing system health check")

    new_state = perform_health_check(state)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :health_check],
      %{
        total_agents: Registry.count_agents(),
        unhealthy_count: MapSet.size(new_state.unhealthy_agents),
        stale_count: MapSet.size(new_state.stale_agents)
      },
      %{}
    )

    # Schedule next check
    schedule_health_check()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    Logger.debug("Collecting system metrics")

    metrics = collect_system_metrics()
    new_state = store_metrics(state, metrics)

    # Schedule next collection
    schedule_metrics_collection()

    {:noreply, new_state}
  end

  ## Private Functions

  defp schedule_health_check do
    Process.send_after(self(), :perform_health_check, @health_check_interval)
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, @metrics_collection_interval)
  end

  defp perform_health_check(state) do
    {:ok, all_agents} = Registry.list_all_agents()
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    unhealthy = MapSet.new()
    stale = MapSet.new()

    # Use Task.async_stream for concurrent health checks with timeout and back-pressure
    timeout_ms = 5_000
    max_concurrency = 10

    results =
      Task.async_stream(
        all_agents,
        fn agent ->
          try do
            {:ok, check_agent_health(agent)}
          rescue
            e ->
              {:error, {:exception, e, __STACKTRACE__}}
          catch
            :exit, reason ->
              {:error, {:exit, reason}}
          end
        end,
        timeout: timeout_ms,
        max_concurrency: max_concurrency,
        on_timeout: :kill_task
      )
      |> Enum.zip(all_agents)
      |> Enum.map(fn
        {{:ok, {:ok, health_status}}, agent} ->
          {agent, health_status}
        {{:exit, _}, agent} ->
          # Timeout or abnormal exit
          {agent, {:error, :timeout}}
        {{:ok, {:error, reason}}, agent} ->
          {agent, {:error, reason}}
      end)

    {unhealthy, stale} =
      Enum.reduce(results, {unhealthy, stale}, fn
        {agent, {:error, :timeout}}, {unh, st} ->
          # Mark as unhealthy, log timeout, and emit telemetry
          Logger.error(
            "[HealthCheckTimeout] GenServer timeout in #{inspect(__MODULE__)}.perform_health_check/1 for agent=#{inspect(agent.id)}"
          )
          :telemetry.execute(
            [:prismatic_agents, :health_check, :timeout],
            %{agent_id: agent.id, module: __MODULE__, function: "perform_health_check", args: [agent.id]},
            %{timestamp: now, process_state: Process.info(self())}
          )
          unh = MapSet.put(unh, agent.id)
          {unh, st}

        {agent, {:error, {:exception, e, stacktrace}}}, {unh, st} ->
          Logger.error(
            "[HealthCheckException] Exception in #{inspect(__MODULE__)}.perform_health_check/1 for agent=#{inspect(agent.id)}: #{Exception.message(e)}\n#{Exception.format_stacktrace(stacktrace)}"
          )
          :telemetry.execute(
            [:prismatic_agents, :health_check, :exception],
            %{agent_id: agent.id, module: __MODULE__, function: "perform_health_check", args: [agent.id], exception: Exception.message(e)},
            %{timestamp: now, stacktrace: stacktrace, process_state: Process.info(self())}
          )
          unh = MapSet.put(unh, agent.id)
          {unh, st}

        {agent, {:error, {:exit, reason}}}, {unh, st} ->
          Logger.error(
            "[HealthCheckExit] Exit in #{inspect(__MODULE__)}.perform_health_check/1 for agent=#{inspect(agent.id)}: #{inspect(reason)}"
          )
          :telemetry.execute(
            [:prismatic_agents, :health_check, :exit],
            %{agent_id: agent.id, module: __MODULE__, function: "perform_health_check", args: [agent.id], exit_reason: inspect(reason)},
            %{timestamp: now, process_state: Process.info(self())}
          )
          unh = MapSet.put(unh, agent.id)
          {unh, st}

        {agent, {:error, reason}}, {unh, st} ->
          # Log all failed health checks with full context, including dependency status and error details
          Logger.error("""
            [HealthCheckFailure] Health check failed for agent=#{inspect(agent.id)}
            Reason: #{inspect(reason)}
            Dependency status: #{inspect(agent.type)}
            Agent metadata: #{inspect(agent)}
          """)
          unh = MapSet.put(unh, agent.id)
          {unh, st}

        {agent, health_status}, {unh, st} when is_map(health_status) ->
          unh =
            if health_status.status == :unhealthy do
              MapSet.put(unh, agent.id)
            else
              unh
            end

          seconds_since_heartbeat = DateTime.diff(now, agent.last_heartbeat)

          st =
            if seconds_since_heartbeat > div(@stale_threshold, 1000) do
              Logger.warning("Stale agent detected: #{agent.id} (#{seconds_since_heartbeat}s)")
              MapSet.put(st, agent.id)
            else
              st
            end

          {unh, st}
      end)

    %{
      state
      | last_health_check: now,
        unhealthy_agents: unhealthy,
        stale_agents: stale
    }
  end

  defp check_agent_health(metadata) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    seconds_since_heartbeat = DateTime.diff(now, metadata.last_heartbeat)

    {status, error_details} =
      cond do
        seconds_since_heartbeat > div(@stale_threshold, 1000) ->
          {:stale, %{reason: "No heartbeat", seconds_since_heartbeat: seconds_since_heartbeat}}
        metadata.status == :error ->
          {:unhealthy, %{reason: "Agent reported error status"}}
        metadata.task_count > 0 and calculate_success_rate(metadata) < 50.0 ->
          {:degraded, %{reason: "Low success rate", success_rate: calculate_success_rate(metadata)}}
        true ->
          {:healthy, %{}}
      end

    %{
      agent_id: metadata.id,
      type: metadata.type,
      status: status,
      last_heartbeat: metadata.last_heartbeat,
      seconds_since_heartbeat: seconds_since_heartbeat,
      task_count: metadata.task_count,
      current_status: metadata.status,
      error_details: error_details
    }
  rescue
    e in RuntimeError ->
      Logger.error(
        "[HealthCheckException] Exception in #{inspect(__MODULE__)}.check_agent_health/1 for agent=#{inspect(metadata.id)}: #{Exception.message(e)}"
      )
      {:error, %{type: :exception, message: Exception.message(e), stacktrace: __STACKTRACE__}}
    e ->
      Logger.error(
        "[HealthCheckException] Exception in #{inspect(__MODULE__)}.check_agent_health/1 for agent=#{inspect(metadata.id)}: #{inspect(e)}"
      )
      {:error, %{type: :exception, message: inspect(e), stacktrace: __STACKTRACE__}}
  catch
    :exit, reason ->
      Logger.error(
        "[HealthCheckExit] Exit in #{inspect(__MODULE__)}.check_agent_health/1 for agent=#{inspect(metadata.id)}: #{inspect(reason)}"
      )
      {:error, %{type: :timeout, reason: inspect(reason)}}
  end

  defp calculate_success_rate(metadata) do
    # Calculate success rate from metadata if available
    task_count = Map.get(metadata, :task_count, 0)
    success_count = Map.get(metadata, :success_count, task_count)
    error_count = Map.get(metadata, :error_count, 0)

    cond do
      task_count == 0 ->
        # No tasks executed yet, assume healthy
        100.0

      success_count > 0 ->
        # Calculate from success count
        (success_count / task_count * 100) |> Float.round(2)

      error_count > 0 ->
        # Calculate from error count (inverse)
        ((task_count - error_count) / task_count * 100) |> Float.round(2)

      true ->
        # Fallback: assume all successful if no error tracking
        100.0
    end
  end

  defp collect_system_health(state) do
    {:ok, all_agents} = Registry.list_all_agents()

    agent_statuses =
      Enum.reduce(all_agents, %{healthy: 0, degraded: 0, unhealthy: 0, stale: 0}, fn agent,
                                                                                      acc ->
        health = check_agent_health(agent)
        Map.update(acc, health.status, 1, &(&1 + 1))
      end)

    %{
      total_agents: length(all_agents),
      healthy_agents: Map.get(agent_statuses, :healthy, 0),
      degraded_agents: Map.get(agent_statuses, :degraded, 0),
      unhealthy_agents: Map.get(agent_statuses, :unhealthy, 0),
      stale_agents: Map.get(agent_statuses, :stale, 0),
      overall_status: determine_overall_status(agent_statuses),
      last_health_check: state.last_health_check,
      unhealthy_agent_ids: MapSet.to_list(state.unhealthy_agents),
      stale_agent_ids: MapSet.to_list(state.stale_agents),
      log_context: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp determine_overall_status(agent_statuses) do
    unhealthy = Map.get(agent_statuses, :unhealthy, 0)
    stale = Map.get(agent_statuses, :stale, 0)
    degraded = Map.get(agent_statuses, :degraded, 0)
    total = Enum.sum(Map.values(agent_statuses))

    cond do
      total == 0 -> :no_agents
      unhealthy + stale > total * 0.5 -> :critical
      unhealthy + stale + degraded > total * 0.3 -> :degraded
      true -> :healthy
    end
  end

  defp collect_system_performance do
    stats = Registry.get_statistics()

    %{
      total_agents: stats.total_agents,
      total_tasks_executed: stats.total_tasks,
      average_tasks_per_agent: stats.average_tasks_per_agent,
      agents_by_status: stats.by_status,
      agents_by_type: stats.by_type,
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp collect_system_metrics do
    {:ok, all_agents} = Registry.list_all_agents()

    total_tasks = Enum.sum(Enum.map(all_agents, & &1.task_count))

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      total_agents: length(all_agents),
      total_tasks: total_tasks,
      average_tasks: if(all_agents != [], do: total_tasks / length(all_agents), else: 0)
    }
  end

  defp store_metrics(state, metrics) do
    # Keep last 100 metrics entries (50 minutes of data at 30s intervals)
    history = [metrics | state.system_metrics_history] |> Enum.take(100)

    %{state | system_metrics_history: history, last_metrics_collection: metrics.timestamp}
  end
end
