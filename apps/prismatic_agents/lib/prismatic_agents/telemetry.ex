defmodule PrismaticAgents.Telemetry do
  @moduledoc """
  Comprehensive telemetry integration for Prismatic Agents.

  Provides full instrumentation and metrics collection for agent lifecycle events,
  task execution, pool management, state transitions, and performance monitoring.
  Integrates with Phoenix Telemetry for observability across the platform.

  ## Event Prefix

  All events use the prefix `[:prismatic, :agents]` for consistency.

  ## Event Types

  ### Agent Lifecycle Events
  - `[:prismatic_agents, :agent, :started]` - Agent initialization complete
  - `[:prismatic_agents, :agent, :stopped]` - Agent shutdown
  - `[:prismatic_agents, :agent, :registered]` - Agent registered in Registry
  - `[:prismatic_agents, :agent, :unregistered]` - Agent unregistered

  ### Execution Events (GP-008 Enhancement)
  - `[:prismatic, :agents, :execute, :start]` - Execution begins
  - `[:prismatic, :agents, :execute, :stop]` - Execution completes successfully
  - `[:prismatic, :agents, :execute, :exception]` - Execution raised an exception

  ### Task Execution Events
  - `[:prismatic_agents, :task, :start]` - Task execution begins
  - `[:prismatic_agents, :task, :stop]` - Task execution completes
  - `[:prismatic_agents, :task, :executed]` - Task completed successfully
  - `[:prismatic_agents, :task, :failed]` - Task execution failed
  - `[:prismatic_agents, :task, :exception]` - Task raised an exception

  ### Pool Events (GP-008 Enhancement)
  - `[:prismatic, :agents, :pool, :checkout]` - Agent checked out from pool
  - `[:prismatic, :agents, :pool, :checkin]` - Agent checked back into pool

  ### State Transition Events (GP-008 Enhancement)
  - `[:prismatic, :agents, :state, :transition]` - Agent state changed

  ### Performance Events
  - `[:prismatic_agents, :metrics, :collected]` - Performance metrics gathered
  - `[:prismatic_agents, :heartbeat]` - Agent heartbeat received
  - `[:prismatic_agents, :health_check]` - Health check performed

  ## Usage

      # Setup telemetry handlers (call once at application start)
      Telemetry.setup()

      # Record agent startup
      Telemetry.agent_started("osint-specialist")

      # Execute with telemetry span (automatic timing and error handling)
      result = Telemetry.execute_span("agent-id", :task_type, %{data: "value"}, fn ->
        # Task execution logic
        {:ok, result}
      end)

      # Record task completion
      Telemetry.task_completed("agent-id", duration_ms, :success)

      # Pool operations
      Telemetry.pool_checkout("agent-id", pool_size: 10, available: 5)
      Telemetry.pool_checkin("agent-id", pool_size: 10, available: 6)

      # State transitions
      Telemetry.state_transition("agent-id", :idle, :busy)

      # Get execution percentiles
      {:ok, percentiles} = Telemetry.get_percentiles("agent-id")

      # Get resource usage
      {:ok, resources} = Telemetry.get_resource_usage()

  ## Metrics Tracked

  - `agent.execute.duration` - Execution time (native time units)
  - `agent.execute.count` - Total executions
  - `agent.execute.success` - Successful executions
  - `agent.execute.failure` - Failed executions
  - `agent.pool.size` - Current pool size
  - `agent.pool.available` - Available workers
  - Agent count (active, idle, busy)
  - Task execution duration (p50, p75, p90, p95, p99)
  - Task success/failure rates
  - Resource utilization (memory, processes, ETS tables)
  - Per-agent and system-wide performance metrics

  ## Related Modules

  - `PrismaticAgents.Telemetry.Handler` - Event handler attachment
  - `PrismaticAgents.Telemetry.MetricsCollector` - Metrics aggregation
  """

  require Logger

  alias PrismaticAgents.Telemetry.MetricsCollector

  # Event prefix for GP-008 enhanced telemetry
  @prefix [:prismatic, :agents]

  # Note: Legacy prefix reserved for backward compatibility but not currently used
  # @legacy_prefix [:prismatic_agents]

  @type agent_id :: String.t() | atom()
  @type duration :: non_neg_integer()
  @type status :: :success | :error | :timeout
  @type event_metadata :: map()
  @type state :: :idle | :busy | :error | :stopped | atom()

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

  ## GP-008 Enhanced Telemetry Functions

  @doc """
  Sets up all telemetry event handlers for agent operations.

  Attaches handlers for all agent telemetry events including:
  - Execute start/stop/exception
  - Pool checkout/checkin
  - State transitions
  - Agent lifecycle events
  - Task execution events

  This function should be called once during application startup.

  ## Examples

      iex> Telemetry.setup()
      :ok
  """
  @spec setup() :: :ok
  def setup do
    events = [
      @prefix ++ [:execute, :start],
      @prefix ++ [:execute, :stop],
      @prefix ++ [:execute, :exception],
      @prefix ++ [:pool, :checkout],
      @prefix ++ [:pool, :checkin],
      @prefix ++ [:state, :transition]
    ]

    :telemetry.attach_many(
      "prismatic-agents-gp008-telemetry",
      events,
      &__MODULE__.handle_gp008_event/4,
      nil
    )

    Logger.info("[Telemetry] GP-008 enhanced telemetry handlers attached for #{length(events)} events")
    :ok
  end

  @doc """
  Executes a function within a telemetry span using the standard prefix.

  This is the recommended way to instrument agent task execution. It automatically:
  - Emits start event with system time
  - Measures execution duration
  - Emits stop event on success
  - Emits exception event on error (and re-raises)
  - Records metrics to MetricsCollector

  Uses the `[:prismatic, :agents, :execute]` event prefix.

  ## Parameters

  - `agent_id` - Agent identifier
  - `task_type` - Type of task being executed
  - `metadata` - Additional metadata map
  - `fun` - Function to execute

  ## Returns

  The result of the function execution.

  ## Examples

      iex> Telemetry.execute_span("osint-agent", :domain_analysis, %{target: "example.com"}, fn ->
      ...>   {:ok, %{result: "data"}}
      ...> end)
      {:ok, %{result: "data"}}
  """
  @spec execute_span(agent_id(), atom(), event_metadata(), (-> term())) :: term()
  def execute_span(agent_id, task_type, metadata \\ %{}, fun) when is_function(fun, 0) do
    normalized_id = normalize_agent_id(agent_id)
    start_time = System.monotonic_time()

    full_metadata =
      Map.merge(metadata, %{
        agent_id: normalized_id,
        task_type: task_type,
        start_time: start_time
      })

    # Emit start event
    :telemetry.execute(
      @prefix ++ [:execute, :start],
      %{system_time: System.system_time(), monotonic_time: start_time},
      full_metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      # Emit stop event
      :telemetry.execute(
        @prefix ++ [:execute, :stop],
        %{duration: duration, duration_ms: duration_ms},
        Map.put(full_metadata, :result, :success)
      )

      # Record success in MetricsCollector
      emit([:execute, :success], %{count: 1, duration_ms: duration_ms}, full_metadata)

      result
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        duration_ms = System.convert_time_unit(duration, :native, :millisecond)

        # Emit exception event
        :telemetry.execute(
          @prefix ++ [:execute, :exception],
          %{duration: duration, duration_ms: duration_ms},
          Map.merge(full_metadata, %{
            kind: :error,
            reason: error,
            stacktrace: __STACKTRACE__
          })
        )

        # Record failure in MetricsCollector
        emit([:execute, :failure], %{count: 1, duration_ms: duration_ms}, full_metadata)

        reraise error, __STACKTRACE__
    end
  end

  @doc """
  Records a pool checkout event.

  Emits telemetry event: `[:prismatic, :agents, :pool, :checkout]`

  ## Parameters

  - `agent_id` - Agent identifier being checked out
  - `opts` - Keyword list with pool metrics:
    - `:pool_size` - Total pool size
    - `:available` - Available workers after checkout
    - `:queue_length` - Current queue length (optional)

  ## Examples

      iex> Telemetry.pool_checkout("worker-1", pool_size: 10, available: 5)
      :ok
  """
  @spec pool_checkout(agent_id(), keyword()) :: :ok
  def pool_checkout(agent_id, opts \\ []) do
    normalized_id = normalize_agent_id(agent_id)

    measurements = %{
      pool_size: Keyword.get(opts, :pool_size, 0),
      available: Keyword.get(opts, :available, 0),
      queue_length: Keyword.get(opts, :queue_length, 0),
      timestamp: System.system_time()
    }

    metadata = %{
      agent_id: normalized_id,
      operation: :checkout
    }

    :telemetry.execute(@prefix ++ [:pool, :checkout], measurements, metadata)

    Logger.debug("[Telemetry] Pool checkout: #{normalized_id}, available: #{measurements.available}")
    :ok
  end

  @doc """
  Records a pool checkin event.

  Emits telemetry event: `[:prismatic, :agents, :pool, :checkin]`

  ## Parameters

  - `agent_id` - Agent identifier being checked in
  - `opts` - Keyword list with pool metrics:
    - `:pool_size` - Total pool size
    - `:available` - Available workers after checkin
    - `:idle_time` - Time agent was idle (optional, in ms)

  ## Examples

      iex> Telemetry.pool_checkin("worker-1", pool_size: 10, available: 6)
      :ok
  """
  @spec pool_checkin(agent_id(), keyword()) :: :ok
  def pool_checkin(agent_id, opts \\ []) do
    normalized_id = normalize_agent_id(agent_id)

    measurements = %{
      pool_size: Keyword.get(opts, :pool_size, 0),
      available: Keyword.get(opts, :available, 0),
      idle_time: Keyword.get(opts, :idle_time, 0),
      timestamp: System.system_time()
    }

    metadata = %{
      agent_id: normalized_id,
      operation: :checkin
    }

    :telemetry.execute(@prefix ++ [:pool, :checkin], measurements, metadata)

    Logger.debug("[Telemetry] Pool checkin: #{normalized_id}, available: #{measurements.available}")
    :ok
  end

  @doc """
  Records an agent state transition event.

  Emits telemetry event: `[:prismatic, :agents, :state, :transition]`

  ## Parameters

  - `agent_id` - Agent identifier
  - `from_state` - Previous state
  - `to_state` - New state

  ## Examples

      iex> Telemetry.state_transition("worker-1", :idle, :busy)
      :ok
  """
  @spec state_transition(agent_id(), state(), state()) :: :ok
  def state_transition(agent_id, from_state, to_state) do
    normalized_id = normalize_agent_id(agent_id)

    measurements = %{
      count: 1,
      timestamp: System.system_time()
    }

    metadata = %{
      agent_id: normalized_id,
      from_state: from_state,
      to_state: to_state
    }

    :telemetry.execute(@prefix ++ [:state, :transition], measurements, metadata)

    Logger.debug("[Telemetry] State transition: #{normalized_id} #{from_state} -> #{to_state}")
    :ok
  end

  @doc """
  Emits a telemetry event with the standard prefix.

  Low-level function for emitting custom telemetry events.

  ## Parameters

  - `event_name` - Event name components (appended to `[:prismatic, :agents]`)
  - `measurements` - Measurements map
  - `metadata` - Metadata map (optional)

  ## Examples

      iex> Telemetry.emit([:custom, :event], %{count: 1}, %{agent_id: "test"})
      :ok
  """
  @spec emit([atom()], map(), map()) :: :ok
  def emit(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(@prefix ++ event_name, measurements, metadata)
    :ok
  end

  # GP-008 event handler
  @doc false
  @spec handle_gp008_event([atom()], map(), map(), term()) :: :ok
  def handle_gp008_event(event, measurements, metadata, _config) do
    Logger.debug("[Telemetry] GP-008 event: #{inspect(event)} - #{inspect(measurements)}")

    # Route to MetricsCollector if running
    if Process.whereis(MetricsCollector) do
      case event do
        [:prismatic, :agents, :execute, :stop] ->
          GenServer.cast(MetricsCollector, {:record, %{
            event: :task_executed,
            agent_id: Map.get(metadata, :agent_id, "unknown"),
            task_type: Map.get(metadata, :task_type, :unknown),
            duration_ms: Map.get(measurements, :duration_ms, 0),
            status: :success,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }})

        [:prismatic, :agents, :execute, :exception] ->
          GenServer.cast(MetricsCollector, {:record, %{
            event: :task_failed,
            agent_id: Map.get(metadata, :agent_id, "unknown"),
            task_type: Map.get(metadata, :task_type, :unknown),
            duration_ms: Map.get(measurements, :duration_ms, 0),
            status: :error,
            error_kind: Map.get(metadata, :kind),
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }})

        [:prismatic, :agents, :state, :transition] ->
          GenServer.cast(MetricsCollector, {:record, %{
            event: :state_transition,
            agent_id: Map.get(metadata, :agent_id, "unknown"),
            from_state: Map.get(metadata, :from_state),
            to_state: Map.get(metadata, :to_state),
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }})

        _ ->
          :ok
      end
    end

    :ok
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
    normalized_id = normalize_agent_id(agent_id)

    # Try to get real metrics from agent registry
    case PrismaticAgents.Registry.get_agent_metadata(normalized_id) do
      {:ok, metadata} ->
        # Calculate real metrics from agent metadata
        task_count = Map.get(metadata, :task_count, 0)
        total_duration = Map.get(metadata, :total_duration, 0)
        success_count = Map.get(metadata, :success_count, task_count)
        error_count = Map.get(metadata, :error_count, 0)
        started_at = Map.get(metadata, :started_at)
        last_task_at = Map.get(metadata, :last_task_at)

        avg_duration =
          if task_count > 0 do
            Float.round(total_duration / task_count, 2)
          else
            0.0
          end

        success_rate =
          if task_count > 0 do
            Float.round(success_count / task_count, 3)
          else
            1.0
          end

        uptime =
          if started_at do
            DateTime.diff(DateTime.utc_now(), started_at, :second)
          else
            0
          end

        %{
          agent_id: normalized_id,
          task_count: task_count,
          total_duration: total_duration,
          avg_duration: avg_duration,
          success_rate: success_rate,
          success_count: success_count,
          error_count: error_count,
          last_task_at: last_task_at,
          status: Map.get(metadata, :status, :unknown),
          uptime: uptime
        }

      {:error, :not_found} ->
        # Agent not found, return empty metrics
        %{
          agent_id: normalized_id,
          task_count: 0,
          total_duration: 0,
          avg_duration: 0.0,
          success_rate: 1.0,
          success_count: 0,
          error_count: 0,
          last_task_at: nil,
          status: :not_found,
          uptime: 0
        }
    end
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
    # Get real system-wide metrics from agent registry
    {:ok, agents} = PrismaticAgents.Registry.list_all_agents()

    # Aggregate metrics across all agents
    {total_tasks, total_duration, total_success, total_errors, status_counts} =
      Enum.reduce(agents, {0, 0, 0, 0, %{idle: 0, busy: 0, error: 0, stopped: 0}}, fn agent,
                                                                                       {tasks,
                                                                                        duration,
                                                                                        success,
                                                                                        errors,
                                                                                        statuses} ->
        agent_tasks = Map.get(agent, :task_count, 0)
        agent_duration = Map.get(agent, :total_duration, 0)
        agent_success = Map.get(agent, :success_count, agent_tasks)
        agent_errors = Map.get(agent, :error_count, 0)
        agent_status = Map.get(agent, :status, :idle)

        new_statuses = Map.update(statuses, agent_status, 1, &(&1 + 1))

        {tasks + agent_tasks, duration + agent_duration, success + agent_success,
         errors + agent_errors, new_statuses}
      end)

    avg_task_duration =
      if total_tasks > 0 do
        Float.round(total_duration / total_tasks, 2)
      else
        0.0
      end

    success_rate =
      if total_tasks > 0 do
        Float.round(total_success / total_tasks, 3)
      else
        1.0
      end

    %{
      total_agents: length(agents),
      active_agents: length(agents) - Map.get(status_counts, :stopped, 0),
      idle_agents: Map.get(status_counts, :idle, 0),
      busy_agents: Map.get(status_counts, :busy, 0),
      error_agents: Map.get(status_counts, :error, 0),
      stopped_agents: Map.get(status_counts, :stopped, 0),
      total_tasks: total_tasks,
      total_duration: total_duration,
      avg_task_duration: avg_task_duration,
      success_rate: success_rate,
      total_success: total_success,
      total_errors: total_errors,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  ## Enhanced Metrics (via MetricsCollector)

  @doc """
  Gets execution time percentiles for a specific agent.

  Returns percentiles (p50, p75, p90, p95, p99) along with min/max values.
  Requires the MetricsCollector to be running.

  ## Examples

      iex> Telemetry.get_percentiles("osint-specialist")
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
  @spec get_percentiles(agent_id()) :: {:ok, map()} | {:error, term()}
  def get_percentiles(agent_id) do
    normalized_id = normalize_agent_id(agent_id)

    if Process.whereis(MetricsCollector) do
      MetricsCollector.get_percentiles(normalized_id)
    else
      {:error, :collector_not_running}
    end
  end

  @doc """
  Gets system-wide execution time percentiles.

  Aggregates all task durations across agents.

  ## Examples

      iex> Telemetry.get_global_percentiles()
      {:ok, %{p50: 1000.0, p95: 5000.0, p99: 10000.0}}
  """
  @spec get_global_percentiles() :: {:ok, map()} | {:error, term()}
  def get_global_percentiles do
    if Process.whereis(MetricsCollector) do
      MetricsCollector.get_global_percentiles()
    else
      {:error, :collector_not_running}
    end
  end

  @doc """
  Gets resource usage metrics.

  Returns current memory usage, process counts, and other system resources.

  ## Examples

      iex> Telemetry.get_resource_usage()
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
    if Process.whereis(MetricsCollector) do
      MetricsCollector.get_resource_usage()
    else
      # Fallback to direct collection if collector not running
      {:ok, collect_resource_usage()}
    end
  end

  @doc """
  Gets a comprehensive dashboard summary.

  Combines system metrics, top agents, resource usage, and percentiles.

  ## Examples

      iex> Telemetry.dashboard_summary()
      {:ok, %{
        system: %{total_agents: 105, ...},
        top_agents: [...],
        resource_usage: %{...},
        percentiles: %{p50: ..., p95: ..., p99: ...}
      }}
  """
  @spec dashboard_summary() :: {:ok, map()}
  def dashboard_summary do
    if Process.whereis(MetricsCollector) do
      MetricsCollector.dashboard_summary()
    else
      # Fallback to basic summary
      {:ok,
       %{
         system: get_system_metrics(),
         top_agents: [],
         resource_usage: collect_resource_usage(),
         percentiles: %{p50: 0.0, p75: 0.0, p90: 0.0, p95: 0.0, p99: 0.0, min: 0.0, max: 0.0},
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc """
  Lists all agent metrics, sorted by execution count.

  ## Options

  - `:limit` - Maximum number of agents to return (default: 100)
  - `:sort_by` - Field to sort by (default: `:execution_count`)
  - `:order` - Sort order `:asc` or `:desc` (default: `:desc`)

  ## Examples

      iex> Telemetry.list_agent_metrics(limit: 10)
      {:ok, [%{agent_id: "agent1", execution_count: 100, ...}]}
  """
  @spec list_agent_metrics(keyword()) :: {:ok, [map()]}
  def list_agent_metrics(opts \\ []) do
    if Process.whereis(MetricsCollector) do
      MetricsCollector.list_agent_metrics(opts)
    else
      # Fallback: get from Registry
      {:ok, agents} = PrismaticAgents.Registry.list_all_agents()

      limit = Keyword.get(opts, :limit, 100)

      metrics =
        agents
        |> Enum.map(fn agent ->
          %{
            agent_id: agent.id,
            execution_count: Map.get(agent, :task_count, 0),
            success_rate: calculate_success_rate(agent),
            avg_duration_ms: 0.0,
            last_execution_at: Map.get(agent, :last_heartbeat)
          }
        end)
        |> Enum.sort_by(& &1.execution_count, :desc)
        |> Enum.take(limit)

      {:ok, metrics}
    end
  end

  @doc """
  Gets enhanced agent metrics from the MetricsCollector.

  Includes percentile data and more detailed execution history.

  ## Examples

      iex> Telemetry.get_enhanced_metrics("osint-specialist")
      {:ok, %{
        agent_id: "osint-specialist",
        execution_count: 42,
        success_rate: 0.952,
        percentiles: %{p50: ..., p95: ..., p99: ...}
      }}
  """
  @spec get_enhanced_metrics(agent_id()) :: {:ok, map()} | {:error, term()}
  def get_enhanced_metrics(agent_id) do
    normalized_id = normalize_agent_id(agent_id)

    if Process.whereis(MetricsCollector) do
      case MetricsCollector.get_agent_metrics(normalized_id) do
        {:ok, metrics} ->
          # Add percentiles if available
          percentiles =
            case MetricsCollector.get_percentiles(normalized_id) do
              {:ok, p} -> p
              _ -> nil
            end

          {:ok, Map.put(metrics, :percentiles, percentiles)}

        error ->
          error
      end
    else
      # Fallback to basic metrics
      {:ok, get_agent_metrics(agent_id)}
    end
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
      ets_tables: Enum.count(ets_tables),
      port_count: :erlang.system_info(:port_count),
      run_queue: :erlang.statistics(:run_queue)
    }
  end

  defp calculate_success_rate(agent) do
    task_count = Map.get(agent, :task_count, 0)
    success_count = Map.get(agent, :success_count, task_count)

    if task_count > 0 do
      Float.round(success_count / task_count, 3)
    else
      1.0
    end
  end
end
