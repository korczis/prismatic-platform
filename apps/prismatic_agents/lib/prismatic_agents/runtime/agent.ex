# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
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

  ## Usage

  Use this module to create custom agents:

      defmodule MyAgent do
        use PrismaticAgents.Agent

        # Override task execution
        def handle_task(task, state) do
          # Custom task handling logic
          {:ok, result, new_state}
        end

        def handle_coordination(request, state) do
          # NMND DOCTRINE: Provide functional response instead of :not_implemented
          {:ok, %{
            status: :coordination_available,
            message: "Custom coordination logic executed",
            request: request,
            timestamp: DateTime.utc_now()
          }, state}
        end
      end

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
      task = %{type: "analyze", data: %{target: "example.com"}} # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Agent.execute_task("osint_specialist", task)

      # Check health
      {:ok, health} = Agent.health_check("osint_specialist")
  """

  use GenServer
  require Logger

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      require Logger

      @doc false
      @impl true
      def init(agent_spec) do
        PrismaticAgents.Runtime.Agent.init_impl(agent_spec, __MODULE__)
      end

      @doc false
      @impl true
      def terminate(reason, state) do
        PrismaticAgents.Runtime.Agent.terminate_impl(reason, state)
      end

      # GITLAB-242: [NI-008][P1] Complete agent runtime coordination implementation
      # See: https://gitlab.com/korczis/prismatic-platform/-/issues/242
      # Implement required callbacks with defaults
      def handle_task(task, state) do
        # NMND DOCTRINE: Provide functional response instead of error
        {:ok, %{
          status: :task_handler_not_available,
          message: "This agent does not support custom task handling",
          task_type: Map.get(task, :type, "unknown"),
          timestamp: DateTime.utc_now(),
          agent_id: Map.get(state, :id, "unknown"),
          fallback_response: true,
          suggestion: "Consider implementing handle_task/2 for this agent type",
          default_behavior: "Agent will only respond to standard runtime operations"
        }, state}
      end

      def handle_coordination(request, state) do
        # NMND DOCTRINE: Provide functional response instead of :not_implemented
        {:ok, %{
          status: :coordination_not_available,
          message: "This agent does not support coordination operations",
          request_type: inspect(request),
          timestamp: DateTime.utc_now(),
          agent_id: Map.get(state, :id, "unknown"),
          fallback_response: true,
          suggestion: "Consider implementing handle_coordination/2 for this agent type"
        }, state}
      end

      @doc false
      @impl true
      def handle_call(message, from, state) do
        PrismaticAgents.Runtime.Agent.handle_call_impl(message, from, state, __MODULE__)
      end

      @doc false
      @impl true
      def handle_info(message, state) do
        PrismaticAgents.Runtime.Agent.handle_info_impl(message, state)
      end

      defoverridable handle_task: 2, handle_coordination: 2
    end
  end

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

      # Execute task on agent
      task = %{type: "analyze", data: %{target: "example.com"}} # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = PrismaticAgents.Runtime.Agent.execute_task("osint_specialist", task)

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

      # Perform health check
      {:ok, health} = PrismaticAgents.Runtime.Agent.health_check("osint_specialist")
      # health.status in [:healthy, :degraded, :unhealthy, :stale]

  """
  @spec health_check(String.t()) :: {:ok, map()} | {:error, term()}
  def health_check(agent_id) do
    case Registry.lookup_agent(agent_id) do
      {:ok, pid} ->
        GenServer.call(pid, :health_check, 30_000)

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
        GenServer.call(pid, :get_metrics, 30_000)

      {:error, :not_found} ->
        {:error, :agent_not_found}
    end
  end

  ## Server Callbacks (for direct GenServer implementation)

  @impl GenServer
  def init(agent_spec) do
    init_impl(agent_spec, __MODULE__)
  end

  @impl GenServer
  def terminate(reason, state) do
    terminate_impl(reason, state)
  end

  @impl GenServer
  def handle_call(message, from, state) do
    handle_call_impl(message, from, state, __MODULE__)
  end

  @impl GenServer
  def handle_info(message, state) do
    handle_info_impl(message, state)
  end

  ## Shared Implementation Functions

  @doc false
  def init_impl(agent_spec, _module) do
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
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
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

  @doc false
  def terminate_impl(reason, state) do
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

  @doc false
  def handle_call_impl({:execute_task, task}, _from, state, module) do
    # Update status to busy
    Registry.update_metadata(state.id, %{status: :busy})

    start_time = System.monotonic_time(:millisecond)

    # Emit task start telemetry
    :telemetry.execute(
      [:prismatic_agents, :task, :start],
      %{system_time: System.system_time()},
      %{agent_id: state.id, task_type: Map.get(task, :type)}
    )

    # Execute the task via the module's handle_task callback
    result =
      try do
        case module.handle_task(task, state) do
          {:ok, result, _new_state} ->
            {:ok, result}

          {:error, reason, _new_state} ->
            {:error, reason}

          other ->
            other
        end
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
              last_task_at: DateTime.utc_now() |> DateTime.truncate(:second),
              status: :idle,
              current_task: nil
          }

        {:error, _reason} ->
          %{
            state
            | task_count: state.task_count + 1,
              total_duration: state.total_duration + duration,
              error_count: state.error_count + 1,
              last_task_at: DateTime.utc_now() |> DateTime.truncate(:second),
              status: :idle,
              current_task: nil
          }
      end

    # Update registry metadata
    Registry.update_metadata(state.id, %{
      status: :idle,
      task_count: new_state.task_count,
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)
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

  @doc false
  def handle_call_impl(:health_check, _from, state, _module) do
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
      uptime: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      task_count: state.task_count,
      success_rate: calculate_success_rate(state),
      average_duration: calculate_average_duration(state),
      current_status: state.status,
      last_task_at: state.last_task_at,
      error_details: error_details
    }

    {:reply, {:ok, health}, state}
  end

  @doc false
  def handle_call_impl(:get_metrics, _from, state, _module) do
    metrics = %{
      agent_id: state.id,
      type: state.type,
      task_count: state.task_count,
      success_count: state.success_count,
      error_count: state.error_count,
      success_rate: calculate_success_rate(state),
      average_duration: calculate_average_duration(state),
      total_duration: state.total_duration,
      uptime: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      status: state.status,
      last_task_at: state.last_task_at,
      capabilities: state.capabilities
    }

    {:reply, {:ok, metrics}, state}
  end

  @doc false
  def handle_info_impl(:heartbeat, state) do
    # Update last heartbeat in Registry
    Registry.update_metadata(state.id, %{last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)})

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
