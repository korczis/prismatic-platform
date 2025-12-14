defmodule PrismaticAgents.Telemetry.MetricsCollector do
  @moduledoc """
  GenServer for collecting and aggregating agent telemetry metrics.

  Maintains real-time metrics with:
  - Execution time tracking with percentiles (p50, p95, p99)
  - Success/failure rates per agent and globally
  - Resource usage monitoring (memory, process count)
  - Rolling windows for time-series data
  - Automatic cleanup of stale metrics

  ## Metrics Collected

  ### Per-Agent Metrics
  - `execution_count` - Total task executions
  - `execution_duration_ms` - Execution durations for percentile calculation
  - `success_count` - Successful task completions
  - `failure_count` - Failed task executions
  - `last_execution_at` - Timestamp of last execution

  ### System-Wide Metrics
  - `total_agents` - Current active agent count
  - `total_executions` - Total executions across all agents
  - `global_success_rate` - System-wide success rate
  - `memory_usage_mb` - Total memory usage
  - `process_count` - Total process count

  ## Usage

      # Get metrics for a specific agent
      {:ok, metrics} = MetricsCollector.get_agent_metrics("osint_specialist")

      # Get system-wide metrics
      {:ok, system_metrics} = MetricsCollector.get_system_metrics()

      # Get execution percentiles
      {:ok, percentiles} = MetricsCollector.get_percentiles("osint_specialist")

      # Reset all metrics
      MetricsCollector.reset()
  """

  use GenServer
  require Logger

  @type agent_id :: String.t()
  @type metric_event :: map()

  @cleanup_interval :timer.minutes(5)
  @max_duration_samples 1000
  @stale_agent_threshold :timer.hours(1)

  defstruct [
    :agent_metrics,
    :system_metrics,
    :started_at,
    :last_cleanup
  ]

  @doc """
  Starts the MetricsCollector process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets metrics for a specific agent.

  ## Examples

      iex> MetricsCollector.get_agent_metrics("osint_specialist")
      {:ok, %{
        agent_id: "osint_specialist",
        execution_count: 42,
        success_count: 40,
        failure_count: 2,
        success_rate: 0.952,
        avg_duration_ms: 1523.5,
        last_execution_at: ~U[2025-01-15 12:00:00Z]
      }}
  """
  @spec get_agent_metrics(agent_id()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_metrics(agent_id) do
    GenServer.call(__MODULE__, {:get_agent_metrics, agent_id}, 5_000)
  end

  @doc """
  Gets system-wide aggregated metrics.

  ## Examples

      iex> MetricsCollector.get_system_metrics()
      {:ok, %{
        total_agents: 105,
        total_executions: 15234,
        global_success_rate: 0.985,
        avg_duration_ms: 2968.42,
        memory_usage_mb: 512.5,
        process_count: 1523,
        uptime_seconds: 86400
      }}
  """
  @spec get_system_metrics() :: {:ok, map()}
  def get_system_metrics do
    GenServer.call(__MODULE__, :get_system_metrics, 5_000)
  end

  @doc """
  Gets execution time percentiles for an agent.

  ## Examples

      iex> MetricsCollector.get_percentiles("osint_specialist")
      {:ok, %{
        p50: 1234.5,
        p75: 2345.6,
        p90: 3456.7,
        p95: 4567.8,
        p99: 5678.9,
        min: 100.0,
        max: 10000.0
      }}
  """
  @spec get_percentiles(agent_id()) :: {:ok, map()} | {:error, :not_found | :no_data}
  def get_percentiles(agent_id) do
    GenServer.call(__MODULE__, {:get_percentiles, agent_id}, 5_000)
  end

  @doc """
  Gets execution time percentiles system-wide.

  ## Examples

      iex> MetricsCollector.get_global_percentiles()
      {:ok, %{p50: 1000.0, p95: 5000.0, p99: 10000.0}}
  """
  @spec get_global_percentiles() :: {:ok, map()}
  def get_global_percentiles do
    GenServer.call(__MODULE__, :get_global_percentiles, 5_000)
  end

  @doc """
  Gets resource usage metrics.

  ## Examples

      iex> MetricsCollector.get_resource_usage()
      {:ok, %{
        memory_mb: 512.5,
        process_count: 1523,
        atom_count: 45678,
        ets_tables: 23,
        port_count: 45
      }}
  """
  @spec get_resource_usage() :: {:ok, map()}
  def get_resource_usage do
    GenServer.call(__MODULE__, :get_resource_usage, 5_000)
  end

  @doc """
  Lists all agents with their metrics, sorted by execution count.

  ## Examples

      iex> MetricsCollector.list_agent_metrics(limit: 10)
      {:ok, [%{agent_id: "agent1", ...}, %{agent_id: "agent2", ...}]}
  """
  @spec list_agent_metrics(keyword()) :: {:ok, [map()]}
  def list_agent_metrics(opts \\ []) do
    GenServer.call(__MODULE__, {:list_agent_metrics, opts}, 5_000)
  end

  @doc """
  Resets all collected metrics.

  ## Examples

      iex> MetricsCollector.reset()
      :ok
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  @doc """
  Gets a summary report suitable for dashboards.

  ## Examples

      iex> MetricsCollector.dashboard_summary()
      {:ok, %{
        system: %{...},
        top_agents: [...],
        resource_usage: %{...},
        percentiles: %{...}
      }}
  """
  @spec dashboard_summary() :: {:ok, map()}
  def dashboard_summary do
    GenServer.call(__MODULE__, :dashboard_summary, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      agent_metrics: %{},
      system_metrics: init_system_metrics(),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_cleanup: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    schedule_cleanup()

    Logger.info("MetricsCollector started")
    {:ok, state}
  end

  @impl true
  def handle_cast({:record, metric}, state) do
    new_state = process_metric(metric, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_agent_metrics, agent_id}, _from, state) do
    result =
      case Map.get(state.agent_metrics, agent_id) do
        nil ->
          {:error, :not_found}

        agent_data ->
          {:ok, format_agent_metrics(agent_id, agent_data)}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_system_metrics, _from, state) do
    metrics = calculate_system_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_percentiles, agent_id}, _from, state) do
    result =
      case Map.get(state.agent_metrics, agent_id) do
        nil ->
          {:error, :not_found}

        agent_data ->
          durations = Map.get(agent_data, :durations, [])

          if durations == [] do
            {:error, :no_data}
          else
            {:ok, calculate_percentiles(durations)}
          end
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_global_percentiles, _from, state) do
    all_durations =
      state.agent_metrics
      |> Map.values()
      |> Enum.flat_map(&Map.get(&1, :durations, []))

    percentiles =
      if all_durations == [] do
        %{p50: 0.0, p75: 0.0, p90: 0.0, p95: 0.0, p99: 0.0, min: 0.0, max: 0.0}
      else
        calculate_percentiles(all_durations)
      end

    {:reply, {:ok, percentiles}, state}
  end

  @impl true
  def handle_call(:get_resource_usage, _from, state) do
    usage = collect_resource_usage()
    {:reply, {:ok, usage}, state}
  end

  @impl true
  def handle_call({:list_agent_metrics, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    sort_by = Keyword.get(opts, :sort_by, :execution_count)
    order = Keyword.get(opts, :order, :desc)

    agents =
      state.agent_metrics
      |> Enum.map(fn {agent_id, data} -> format_agent_metrics(agent_id, data) end)
      |> Enum.sort_by(&Map.get(&1, sort_by, 0), order)
      |> Enum.take(limit)

    {:reply, {:ok, agents}, state}
  end

  @impl true
  def handle_call(:reset, _from, _state) do
    new_state = %__MODULE__{
      agent_metrics: %{},
      system_metrics: init_system_metrics(),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_cleanup: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("MetricsCollector reset")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:dashboard_summary, _from, state) do
    system_metrics = calculate_system_metrics(state)

    top_agents =
      state.agent_metrics
      |> Enum.map(fn {agent_id, data} -> format_agent_metrics(agent_id, data) end)
      |> Enum.sort_by(& &1.execution_count, :desc)
      |> Enum.take(10)

    all_durations =
      state.agent_metrics
      |> Map.values()
      |> Enum.flat_map(&Map.get(&1, :durations, []))

    percentiles =
      if all_durations == [] do
        %{p50: 0.0, p75: 0.0, p90: 0.0, p95: 0.0, p99: 0.0, min: 0.0, max: 0.0}
      else
        calculate_percentiles(all_durations)
      end

    summary = %{
      system: system_metrics,
      top_agents: top_agents,
      resource_usage: collect_resource_usage(),
      percentiles: percentiles,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, {:ok, summary}, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_stale_metrics(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # Private Functions

  defp init_system_metrics do
    %{
      total_executions: 0,
      total_success: 0,
      total_failures: 0,
      total_duration_ms: 0,
      agent_starts: 0,
      agent_stops: 0,
      heartbeats: 0,
      health_checks: 0
    }
  end

  defp process_metric(%{event: event} = metric, state) do
    case event do
      :agent_started ->
        update_system_counter(state, :agent_starts)

      :agent_stopped ->
        update_system_counter(state, :agent_stops)

      :task_start ->
        state

      :task_executed ->
        state
        |> update_agent_execution(metric, :success)
        |> update_system_execution(metric, :success)

      :task_failed ->
        state
        |> update_agent_execution(metric, :failure)
        |> update_system_execution(metric, :failure)

      :task_completed ->
        # Already handled by executed/failed
        state

      :heartbeat ->
        update_system_counter(state, :heartbeats)

      :health_check ->
        update_system_counter(state, :health_checks)

      :health_check_error ->
        state

      _ ->
        state
    end
  end

  defp update_system_counter(state, field) do
    system_metrics = Map.update(state.system_metrics, field, 1, &(&1 + 1))
    %{state | system_metrics: system_metrics}
  end

  defp update_agent_execution(state, metric, status) do
    agent_id = Map.get(metric, :agent_id, "unknown")
    duration = Map.get(metric, :duration_ms, 0)
    timestamp = Map.get(metric, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    agent_data =
      Map.get(state.agent_metrics, agent_id, %{
        execution_count: 0,
        success_count: 0,
        failure_count: 0,
        total_duration_ms: 0,
        durations: [],
        first_execution_at: timestamp,
        last_execution_at: nil
      })

    updated_data =
      agent_data
      |> Map.update!(:execution_count, &(&1 + 1))
      |> Map.update!(:total_duration_ms, &(&1 + duration))
      |> Map.put(:last_execution_at, timestamp)
      |> update_status_count(status)
      |> add_duration_sample(duration)

    agent_metrics = Map.put(state.agent_metrics, agent_id, updated_data)
    %{state | agent_metrics: agent_metrics}
  end

  defp update_status_count(data, :success) do
    Map.update!(data, :success_count, &(&1 + 1))
  end

  defp update_status_count(data, :failure) do
    Map.update!(data, :failure_count, &(&1 + 1))
  end

  defp add_duration_sample(data, duration) when is_number(duration) do
    durations = Map.get(data, :durations, [])
    # Keep only the most recent samples for memory efficiency
    new_durations = [duration | Enum.take(durations, @max_duration_samples - 1)]
    Map.put(data, :durations, new_durations)
  end

  defp add_duration_sample(data, _), do: data

  defp update_system_execution(state, metric, status) do
    duration = Map.get(metric, :duration_ms, 0)

    system_metrics =
      state.system_metrics
      |> Map.update!(:total_executions, &(&1 + 1))
      |> Map.update!(:total_duration_ms, &(&1 + duration))
      |> then(fn metrics ->
        case status do
          :success -> Map.update!(metrics, :total_success, &(&1 + 1))
          :failure -> Map.update!(metrics, :total_failures, &(&1 + 1))
        end
      end)

    %{state | system_metrics: system_metrics}
  end

  defp format_agent_metrics(agent_id, data) do
    execution_count = Map.get(data, :execution_count, 0)
    success_count = Map.get(data, :success_count, 0)
    total_duration = Map.get(data, :total_duration_ms, 0)

    success_rate =
      if execution_count > 0 do
        Float.round(success_count / execution_count, 3)
      else
        1.0
      end

    avg_duration =
      if execution_count > 0 do
        Float.round(total_duration / execution_count, 2)
      else
        0.0
      end

    %{
      agent_id: agent_id,
      execution_count: execution_count,
      success_count: success_count,
      failure_count: Map.get(data, :failure_count, 0),
      success_rate: success_rate,
      total_duration_ms: total_duration,
      avg_duration_ms: avg_duration,
      first_execution_at: Map.get(data, :first_execution_at),
      last_execution_at: Map.get(data, :last_execution_at)
    }
  end

  defp calculate_system_metrics(state) do
    sys = state.system_metrics
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    uptime = DateTime.diff(now, state.started_at, :second)

    total_executions = Map.get(sys, :total_executions, 0)
    total_success = Map.get(sys, :total_success, 0)
    total_duration = Map.get(sys, :total_duration_ms, 0)

    success_rate =
      if total_executions > 0 do
        Float.round(total_success / total_executions, 3)
      else
        1.0
      end

    avg_duration =
      if total_executions > 0 do
        Float.round(total_duration / total_executions, 2)
      else
        0.0
      end

    resource_usage = collect_resource_usage()

    %{
      total_agents: map_size(state.agent_metrics),
      total_executions: total_executions,
      total_success: total_success,
      total_failures: Map.get(sys, :total_failures, 0),
      global_success_rate: success_rate,
      total_duration_ms: total_duration,
      avg_duration_ms: avg_duration,
      agent_starts: Map.get(sys, :agent_starts, 0),
      agent_stops: Map.get(sys, :agent_stops, 0),
      heartbeats: Map.get(sys, :heartbeats, 0),
      health_checks: Map.get(sys, :health_checks, 0),
      uptime_seconds: uptime,
      started_at: state.started_at,
      memory_usage_mb: resource_usage.memory_mb,
      process_count: resource_usage.process_count
    }
  end

  defp calculate_percentiles([]), do: %{min: 0.0, max: 0.0, p50: 0.0, p75: 0.0, p90: 0.0, p95: 0.0, p99: 0.0}

  defp calculate_percentiles(durations) when is_list(durations) do
    sorted = Enum.sort(durations)
    count = Enum.count(sorted)

    %{
      min: List.first(sorted) |> to_float(),
      max: List.last(sorted) |> to_float(),
      p50: percentile_value(sorted, count, 0.50),
      p75: percentile_value(sorted, count, 0.75),
      p90: percentile_value(sorted, count, 0.90),
      p95: percentile_value(sorted, count, 0.95),
      p99: percentile_value(sorted, count, 0.99)
    }
  end

  defp calculate_percentiles(_), do: %{min: 0.0, max: 0.0, p50: 0.0, p75: 0.0, p90: 0.0, p95: 0.0, p99: 0.0}

  defp percentile_value(sorted, count, percentile) do
    index = trunc(percentile * (count - 1))
    Enum.at(sorted, index, 0) |> to_float()
  end

  defp to_float(value) when is_float(value), do: value
  defp to_float(value) when is_integer(value), do: value / 1.0
  defp to_float(_), do: 0.0

  defp collect_resource_usage do
    memory = :erlang.memory()
    ets_tables = :ets.all()

    %{
      memory_mb: Float.round(Keyword.get(memory, :total, 0) / 1_048_576, 2),
      memory_processes_mb: Float.round(Keyword.get(memory, :processes, 0) / 1_048_576, 2),
      memory_binary_mb: Float.round(Keyword.get(memory, :binary, 0) / 1_048_576, 2),
      memory_ets_mb: Float.round(Keyword.get(memory, :ets, 0) / 1_048_576, 2),
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      atom_count: :erlang.system_info(:atom_count),
      atom_limit: :erlang.system_info(:atom_limit),
      ets_tables: Enum.count(ets_tables),
      port_count: :erlang.system_info(:port_count),
      port_limit: :erlang.system_info(:port_limit),
      run_queue: :erlang.statistics(:run_queue)
    }
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp cleanup_stale_metrics(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    threshold_seconds = div(@stale_agent_threshold, 1000)

    agent_metrics =
      state.agent_metrics
      |> Enum.filter(fn {_agent_id, data} ->
        last_exec = Map.get(data, :last_execution_at)

        if last_exec do
          DateTime.diff(now, last_exec, :second) < threshold_seconds
        else
          true
        end
      end)
      |> Map.new()

    removed_count = map_size(state.agent_metrics) - map_size(agent_metrics)

    if removed_count > 0 do
      Logger.info("MetricsCollector cleaned up #{removed_count} stale agent metrics")
    end

    %{state | agent_metrics: agent_metrics, last_cleanup: now}
  end
end
