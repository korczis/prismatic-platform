defmodule PrismaticAgents.Runtime.Agent do
  @moduledoc """
  Base GenServer implementation for all agent processes.

  Provides the runtime foundation for individual agents with:
  - Process lifecycle management
  - Task execution with telemetry
  - Health check responses
  - Heartbeat system for monitoring
  - Performance metrics tracking
  - Integration with Registry

  ## Agent Lifecycle

  1. **Initialization**: Agent starts via `start_link/1`, registers with Registry
  2. **Idle State**: Agent waits for tasks, sends periodic heartbeats
  3. **Execution**: Agent executes tasks, tracks performance
  4. **Shutdown**: Agent unregisters, cleans up resources

  ## Examples

      # Start an agent
      spec = %{
        id: "osint_specialist",
        type: "intelligence",
        capabilities: ["osint", "data_analysis"],
        config: %{max_concurrent_tasks: 5}
      }
      {:ok, pid} = Agent.start_link(spec)

      # Execute a task
      task = %{type: "analyze", data: %{target: "example.com"}}
      {:ok, result} = Agent.execute_task("osint_specialist", task)

      # Check health
      {:ok, health} = Agent.health_check("osint_specialist")
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Registry

  @heartbeat_interval :timer.seconds(30)
  @task_timeout :timer.minutes(5)

  ## Client API

  @doc """
  Starts an agent process linked to the current process.

  Automatically registers the agent with the Registry using a via tuple.

  ## Parameters

  - `agent_spec` - Agent specification map with:
    - `:id` (required) - Unique agent identifier
    - `:type` (required) - Agent type/classification
    - `:capabilities` (required) - List of capabilities
    - `:config` (optional) - Configuration map
    - `:metadata` (optional) - Additional metadata

  ## Examples

      iex> spec = %{id: "test", type: "test", capabilities: ["testing"]}
      iex> {:ok, pid} = Agent.start_link(spec)
      iex> is_pid(pid)
      true
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(agent_spec) do
    GenServer.start_link(
      __MODULE__,
      agent_spec,
      name: Registry.via_tuple(agent_spec.id)
    )
  end

  @doc """
  Executes a task on the specified agent.

  ## Parameters

  - `agent_id` - Agent identifier
  - `task` - Task specification map

  ## Examples

      iex> task = %{type: "analyze", data: %{target: "example.com"}}
      iex> {:ok, result} = Agent.execute_task("osint_specialist", task)
  """
  @spec execute_task(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_task(agent_id, task) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        GenServer.call(pid, {:execute_task, task}, @task_timeout)

      {:error, :not_found} ->
        {:error, :agent_not_found}
    end
  end

  @doc """
  Performs a health check on the specified agent.

  ## Examples

      iex> {:ok, health} = Agent.health_check("osint_specialist")
      iex> health.status
      :healthy
  """
  @spec health_check(String.t()) :: {:ok, map()} | {:error, term()}
  def health_check(agent_id) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        GenServer.call(pid, :health_check)

      {:error, :not_found} ->
        {:error, :agent_not_found}
    end
  end

  @doc """
  Gets performance metrics for the specified agent.

  ## Examples

      iex> {:ok, metrics} = Agent.get_metrics("osint_specialist")
      iex> metrics.task_count
      42
  """
  @spec get_metrics(String.t()) :: {:ok, map()} | {:error, term()}
  def get_metrics(agent_id) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        GenServer.call(pid, :get_metrics)

      {:error, :not_found} ->
        {:error, :agent_not_found}
    end
  end

  ## Server Callbacks

  @impl true
  def init(agent_spec) do
    # Validate required fields
    case validate_agent_spec(agent_spec) do
      :ok ->
        # Register with Registry
        Registry.register_agent(self(), agent_spec)

        # Initialize state
        state = %{
          id: agent_spec.id,
          type: agent_spec.type,
          capabilities: agent_spec.capabilities,
          config: Map.get(agent_spec, :config, %{}),
          metadata: Map.get(agent_spec, :metadata, %{}),
          status: :idle,
          task_count: 0,
          total_duration: 0,
          success_count: 0,
          error_count: 0,
          current_task: nil,
          started_at: DateTime.utc_now(),
          last_task_at: nil
        }

        # Schedule first heartbeat
        schedule_heartbeat()

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_agents, :agent, :started],
          %{count: 1},
          %{agent_id: agent_spec.id, type: agent_spec.type}
        )

        Logger.info("Agent started: #{agent_spec.id} (#{agent_spec.type})")

        {:ok, state}

      {:error, reason} ->
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:execute_task, task}, _from, state) do
    # Update status to busy
    Registry.update_metadata(state.id, %{status: :busy})

    start_time = System.monotonic_time(:millisecond)

    # Emit task start telemetry
    :telemetry.execute(
      [:prismatic_agents, :task, :start],
      %{system_time: System.system_time()},
      %{agent_id: state.id, task_type: Map.get(task, :type)}
    )

    # Execute the task
    result =
      try do
        execute_task_impl(task, state)
      rescue
        error ->
          Logger.error("Task execution failed: #{inspect(error)}")
          {:error, {:execution_failed, error}}
      end

    # Calculate duration
    duration = System.monotonic_time(:millisecond) - start_time

    # Update state and metrics
    new_state =
      case result do
        {:ok, _result} ->
          %{
            state
            | task_count: state.task_count + 1,
              total_duration: state.total_duration + duration,
              success_count: state.success_count + 1,
              last_task_at: DateTime.utc_now(),
              status: :idle,
              current_task: nil
          }

        {:error, _reason} ->
          %{
            state
            | task_count: state.task_count + 1,
              total_duration: state.total_duration + duration,
              error_count: state.error_count + 1,
              last_task_at: DateTime.utc_now(),
              status: :idle,
              current_task: nil
          }
      end

    # Update registry metadata
    Registry.update_metadata(state.id, %{
      status: :idle,
      task_count: new_state.task_count,
      last_heartbeat: DateTime.utc_now()
    })

    # Emit task completion telemetry
    event_name =
      case result do
        {:ok, _} -> [:prismatic_agents, :task, :executed]
        {:error, _} -> [:prismatic_agents, :task, :failed]
      end

    :telemetry.execute(
      event_name,
      %{duration: duration},
      %{agent_id: state.id, task_type: Map.get(task, :type)}
    )

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    {status, error_details} =
      cond do
        state.status == :error ->
          {:unhealthy, %{reason: "Agent process in error state"}}
        state.error_count > 0 and calculate_success_rate(state) < 50.0 ->
          {:degraded, %{reason: "Low success rate", success_rate: calculate_success_rate(state)}}
        true ->
          {:healthy, %{}}
      end

    health = %{
      status: status,
      agent_id: state.id,
      type: state.type,
      uptime: DateTime.diff(DateTime.utc_now(), state.started_at),
      task_count: state.task_count,
      success_rate: calculate_success_rate(state),
      average_duration: calculate_average_duration(state),
      current_status: state.status,
      last_task_at: state.last_task_at,
      error_details: error_details
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      agent_id: state.id,
      type: state.type,
      task_count: state.task_count,
      success_count: state.success_count,
      error_count: state.error_count,
      success_rate: calculate_success_rate(state),
      average_duration: calculate_average_duration(state),
      total_duration: state.total_duration,
      uptime: DateTime.diff(DateTime.utc_now(), state.started_at),
      status: state.status,
      last_task_at: state.last_task_at,
      capabilities: state.capabilities
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Update last heartbeat in Registry
    Registry.update_metadata(state.id, %{last_heartbeat: DateTime.utc_now()})

    # Emit heartbeat telemetry
    :telemetry.execute(
      [:prismatic_agents, :heartbeat],
      %{count: 1},
      %{agent_id: state.id, status: state.status}
    )

    # Schedule next heartbeat
    schedule_heartbeat()

    {:noreply, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, state) do
    Logger.info("Agent stopping: #{state.id} - Reason: #{inspect(reason)}")

    # Unregister from Registry
    Registry.unregister_agent(state.id)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :agent, :stopped],
      %{count: 1},
      %{agent_id: state.id, reason: reason}
    )

    :ok
  end

  ## Private Functions

  defp validate_agent_spec(spec) do
    required_fields = [:id, :type, :capabilities]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(spec, field)
      end)

    case missing_fields do
      [] ->
        :ok

      fields ->
        {:error, {:missing_required_fields, fields}}
    end
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp execute_task_impl(task, state) do
    # Default implementation - can be overridden by specific agent types
    # This is a placeholder that will be extended by the agent loader
    # to call specific agent logic based on agent type

    Logger.debug("Executing task on agent #{state.id}: #{inspect(task)}")

    # For now, return a mock successful result
    # Real implementation will be provided by agent-specific modules
    {:ok,
     %{
       agent_id: state.id,
       task_type: Map.get(task, :type),
       result: "Task executed successfully",
       executed_at: DateTime.utc_now()
     }}
  end

  defp calculate_success_rate(state) do
    if state.task_count > 0 do
      state.success_count / state.task_count * 100.0
    else
      100.0
    end
  end

  defp calculate_average_duration(state) do
    if state.task_count > 0 do
      state.total_duration / state.task_count
    else
      0.0
    end
  end
end
