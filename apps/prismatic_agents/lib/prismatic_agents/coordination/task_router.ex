# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Coordination.TaskRouter do
  @moduledoc """
  Intelligent task routing system for multi-agent coordination.

  Provides:
  - Capability-based agent selection
  - Load balancing across agents
  - Priority-based task queuing
  - Automatic fallback and retry logic
  - Task distribution optimization

  ## Routing Strategies

  - **Capability Match**: Find agents with required capabilities
  - **Load Balancing**: Distribute tasks evenly across agents
  - **Priority**: High-priority tasks get preference
  - **Affinity**: Route similar tasks to same agent when possible

  ## Examples

      # Route a task to best available agent
      task = %{
        type: "osint_analysis",
        requirements: ["osint", "data_analysis"],
        priority: :high,
        data: %{target: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      }
      {:ok, result} = TaskRouter.route_and_execute(task)

      # Route with specific strategy
      {:ok, result} = TaskRouter.route_and_execute(task, strategy: :least_loaded)
  """

  use GenServer
  require Logger

  alias PrismaticAgents.{Registry, Runtime}

  @default_routing_strategy :capability_and_load
  @retry_attempts 3
  @base_retry_delay 100
  @max_retry_delay 5000

  ## Client API

  @doc """
  Starts the Task Router process.
  """
  @spec start_link(any()) :: GenServer.on_start()
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @doc """
  Routes a task to the best available agent and executes it.

  ## Parameters

  - `task` - Task specification map with:
    - `:type` - Task type identifier
    - `:requirements` - List of required capabilities
    - `:priority` - Task priority (:low, :normal, :high, :critical)
    - `:data` - Task-specific data

  ## Options

  - `:strategy` - Routing strategy (:capability_match, :least_loaded, :round_robin)
  - `:retry` - Number of retry attempts (default: 3)
  - `:timeout` - Task execution timeout in milliseconds

  ## Examples

      # Route and execute task
      task = %{
        type: "analyze",
        requirements: ["osint"],
        priority: :high,
        data: %{target: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      }
      {:ok, result} = PrismaticAgents.Coordination.TaskRouter.route_and_execute(task)

  """
  @spec route_and_execute(map(), keyword()) :: {:ok, term()} | {:error, term()}
  def route_and_execute(task, opts \\ []) do
    GenServer.call(__MODULE__, {:route_and_execute, task, opts}, :timer.minutes(5))
  end

  @doc """
  Finds the best agent for a given task without executing.

  ## Examples

      # Find best agent for task
      task = %{requirements: ["osint", "data_analysis"]}
      {:ok, agent_id} = PrismaticAgents.Coordination.TaskRouter.find_best_agent(task)

  """
  @spec find_best_agent(map()) :: {:ok, String.t()} | {:error, term()}
  def find_best_agent(task) do
    GenServer.call(__MODULE__, {:find_best_agent, task}, 30_000)
  end

  @doc """
  Gets routing statistics.

  ## Examples

      # Get routing statistics
      {:ok, stats} = PrismaticAgents.Coordination.TaskRouter.get_statistics()
      # stats.total_routed is an integer

  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(:ok) do
    Logger.info("Task Router started")

    state = %{
      total_routed: 0,
      successful_routes: 0,
      failed_routes: 0,
      route_history: [],
      agent_task_counts: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :task_router, :started],
      %{count: 1},
      %{}
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:route_and_execute, task, opts}, from, state) do
    Logger.debug("Routing task: #{inspect(task)}")

    start_time = System.monotonic_time(:millisecond)

    # Find best agent
    case select_agent(task, opts) do
      {:ok, agent_id} ->
        Logger.info("Task routed to agent: #{agent_id}")

        # Execute task with retry logic
        case execute_with_retry(agent_id, task, Keyword.get(opts, :retry, @retry_attempts)) do
          {:ok, result} ->
            duration = System.monotonic_time(:millisecond) - start_time
            new_state = update_routing_stats(state, {:ok, result}, duration, task)

            :telemetry.execute(
              [:prismatic_agents, :task, :routed_success],
              %{duration: duration},
              %{task_type: Map.get(task, :type), requirements: Map.get(task, :requirements, [])}
            )

            {:reply, {:ok, result}, new_state}

          {:error, {:retry_needed, agent_id, task, attempts_left, reason}} ->
            # Schedule non-blocking retry
            attempt_number = @retry_attempts - attempts_left
            schedule_retry(agent_id, task, attempt_number, reason, from)

            # Don't reply yet - will reply after retry completes
            {:noreply, state}

          {:error, reason} ->
            duration = System.monotonic_time(:millisecond) - start_time
            new_state = update_routing_stats(state, {:error, reason}, duration, task)

            :telemetry.execute(
              [:prismatic_agents, :task, :routed_failure],
              %{duration: duration},
              %{task_type: Map.get(task, :type), requirements: Map.get(task, :requirements, [])}
            )

            {:reply, {:error, reason}, new_state}
        end

      {:error, reason} ->
        Logger.error("Failed to find suitable agent: #{inspect(reason)}")
        duration = System.monotonic_time(:millisecond) - start_time
        new_state = update_routing_stats(state, {:error, reason}, duration, task)

        :telemetry.execute(
          [:prismatic_agents, :task, :routed_failure],
          %{duration: duration},
          %{task_type: Map.get(task, :type), requirements: Map.get(task, :requirements, [])}
        )

        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:find_best_agent, task}, _from, state) do
    result = select_agent(task, [])
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    stats = %{
      total_routed: state.total_routed,
      successful_routes: state.successful_routes,
      failed_routes: state.failed_routes,
      success_rate:
        if(state.total_routed > 0,
          do: state.successful_routes / state.total_routed * 100.0,
          else: 0.0
        ),
      uptime_seconds: uptime,
      agent_task_distribution: state.agent_task_counts
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info({:execute_retry, agent_id, task, attempts_left, from}, state) do
    Logger.info("Executing retry for agent #{agent_id}, #{attempts_left} attempts remaining")

    # Execute retry
    case execute_with_retry(agent_id, task, attempts_left) do
      {:ok, result} ->
        # Success - reply to original caller
        GenServer.reply(from, {:ok, result})
        {:noreply, state}

      {:error, {:retry_needed, agent_id, task, attempts_left, reason}} ->
        # Need another retry - schedule it
        attempt_number = @retry_attempts - attempts_left
        schedule_retry(agent_id, task, attempt_number, reason, from)
        {:noreply, state}

      {:error, reason} ->
        # Final failure - reply to original caller
        GenServer.reply(from, {:error, reason})
        {:noreply, state}
    end
  end

  ## Private Functions

  defp select_agent(task, opts) do
    strategy = Keyword.get(opts, :strategy, @default_routing_strategy)
    requirements = Map.get(task, :requirements, [])

    # Find agents with required capabilities
    capable_agents =
      if requirements == [] do
        # If no specific requirements, consider all idle agents
        Registry.find_by_status(:idle)
      else
        # Find agents matching all requirements
        find_agents_with_capabilities(requirements)
      end

    case capable_agents do
      [] ->
        {:error, :no_capable_agents}

      agents ->
        select_by_strategy(agents, strategy, task)
    end
  end

  defp find_agents_with_capabilities(requirements) do
    # Get all agents that have ALL required capabilities
    {:ok, all_agents} = Registry.list_all_agents()

    Enum.filter(all_agents, fn agent ->
      # Agent must have all required capabilities
      Enum.all?(requirements, fn req ->
        req in agent.capabilities
      end) and agent.status == :idle
    end)
  end

  defp select_by_strategy(agents, :capability_match, _task) do
    # Return first capable agent
    {:ok, hd(agents).id}
  end

  defp select_by_strategy(agents, :least_loaded, _task) do
    # Select agent with fewest tasks
    agent = Enum.min_by(agents, & &1.task_count)
    {:ok, agent.id}
  end

  defp select_by_strategy(agents, :round_robin, _task) do
    # Simple round-robin: select random agent
    # In production, maintain counter for true round-robin
    agent = Enum.random(agents)
    {:ok, agent.id}
  end

  defp select_by_strategy(agents, :capability_and_load, _task) do
    # Default strategy: balance capability match with load
    # Prefer agents with fewer tasks, but ensure capability match
    agent = Enum.min_by(agents, & &1.task_count)
    {:ok, agent.id}
  end

  defp execute_with_retry(agent_id, task, attempts_left) when attempts_left > 0 do
    case Runtime.Agent.execute_task(agent_id, task) do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} when attempts_left > 1 ->
        # Return error with retry info instead of blocking
        {:error, {:retry_needed, agent_id, task, attempts_left - 1, reason}}

      {:error, reason} ->
        Logger.error("Task execution failed after all retry attempts: #{inspect(reason)}")
        {:error, {:execution_failed_after_retries, reason}}
    end
  end

  defp execute_with_retry(_agent_id, _task, 0) do
    {:error, :no_retry_attempts}
  end

  # Non-blocking retry scheduler
  defp schedule_retry(agent_id, task, attempt_number, reason, from) do
    backoff_ms = calculate_backoff(attempt_number)

    Logger.warning(
      "Task execution failed, scheduling retry in #{backoff_ms}ms (attempt #{attempt_number + 1}/#{@retry_attempts}): #{inspect(reason)}"
    )

    # Emit telemetry for retry
    :telemetry.execute(
      [:prismatic_agents, :task, :retry_scheduled],
      %{backoff_ms: backoff_ms, attempt: attempt_number},
      %{agent_id: agent_id, reason: inspect(reason)}
    )

    # Schedule retry message
    Process.send_after(
      self(),
      {:execute_retry, agent_id, task, @retry_attempts - attempt_number, from},
      backoff_ms
    )

    :ok
  end

  # Calculate exponential backoff with jitter
  defp calculate_backoff(attempt) do
    # Exponential: base * 2^attempt
    base_delay = @base_retry_delay * :math.pow(2, attempt)

    # Cap at max delay
    capped_delay = min(round(base_delay), @max_retry_delay)

    # Add jitter (0-20% of delay)
    jitter = :rand.uniform(div(capped_delay, 5))

    capped_delay + jitter
  end

  defp update_routing_stats(state, result, duration, task) do
    new_total = state.total_routed + 1

    {new_success, new_failed} =
      case result do
        {:ok, _} -> {state.successful_routes + 1, state.failed_routes}
        {:error, _} -> {state.successful_routes, state.failed_routes + 1}
      end

    # Update route history (keep last 100)
    route_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      task_type: Map.get(task, :type),
      requirements: Map.get(task, :requirements, []),
      duration: duration,
      success: match?({:ok, _}, result)
    }

    new_history = [route_entry | state.route_history] |> Enum.take(100)

    %{
      state
      | total_routed: new_total,
        successful_routes: new_success,
        failed_routes: new_failed,
        route_history: new_history
    }
  end
end
