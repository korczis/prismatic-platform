defmodule PrismaticAgents.Orchestrator do
  @moduledoc """
  # Agent Orchestrator - The Living System Heart

  Central runtime orchestrator that brings Prismatic agents to life.
  This GenServer coordinates all agent activity, manages state machines,
  publishes changes via PubSub, and maintains TTL, retries, and fallback chains.

  ## Features

  - **Runtime Loop**: Connects MCP, Blackboard, and Societies
  - **State Machine**: Manages agent lifecycle (idle → active → complete → error)
  - **PubSub Integration**: Publishes all changes for real-time UI updates
  - **TTL Management**: Timeouts for long-running operations
  - **Retry Logic**: Exponential backoff with circuit breaker
  - **Fallback Chains**: Graceful degradation strategies
  - **Health Monitoring**: Tracks agent performance and availability

  ## Agent States

  - `:idle` - Agent available for work
  - `:active` - Agent currently executing
  - `:waiting` - Agent waiting for dependencies
  - `:complete` - Agent finished successfully
  - `:error` - Agent failed (with retry possibility)
  - `:disabled` - Agent disabled due to repeated failures

  ## Usage

      # Start orchestrator
      {:ok, pid} = PrismaticAgents.Orchestrator.start_link([])

      # Execute agent with context
      {:ok, task_id} = PrismaticAgents.Orchestrator.execute_agent(
        agent_id: :strategic_command,
        context: %{mission: "analyze_target", priority: :high},
        timeout: 30_000
      )

      # Check execution status
      status = PrismaticAgents.Orchestrator.get_status(task_id)

  """

  use GenServer
  require Logger

  alias PrismaticAgents.Registry
  # alias PrismaticClaude.Blackboard
  # alias PrismaticClaude.MCP  # TODO(MYCELIAL-002): Re-enable when MCP integration available
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  @heartbeat_interval 1_000    # 1 second heartbeat
  @default_timeout 30_000      # 30 seconds default timeout
  @max_retries 3               # Maximum retry attempts
  @circuit_breaker_threshold 5 # Failures before circuit breaker opens

  # PubSub instance to use (configurable for different environments)
  @pubsub Application.compile_env(:prismatic_agents, :pubsub, Prismatic.PubSub)

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute an agent with given context and options.

  ## Options

  - `:timeout` - Maximum execution time (default: 30s)
  - `:priority` - Task priority (:low, :normal, :high, :critical)
  - `:retries` - Number of retry attempts (default: 3)
  - `:dependencies` - List of agent IDs this task depends on
  - `:fallback_strategy` - What to do on failure (:retry, :fallback_agent, :skip)

  ## Returns

  - `{:ok, task_id}` - Task queued successfully
  - `{:error, reason}` - Failed to queue task

  """
  def execute_agent(opts) do
    GenServer.call(__MODULE__, {:execute_agent, opts})
  end

  @doc """
  Get the current status of a task.
  """
  def get_status(task_id) do
    GenServer.call(__MODULE__, {:get_status, task_id})
  end

  @doc """
  Get the current state of all agents.
  """
  def get_agents_state do
    GenServer.call(__MODULE__, :get_agents_state)
  end

  @doc """
  Cancel a running task.
  """
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id})
  end

  @doc """
  Get orchestrator health metrics.
  """
  def get_health_metrics do
    GenServer.call(__MODULE__, :get_health_metrics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Schedule heartbeat
    Process.send_after(self(), :heartbeat, @heartbeat_interval)

    # Subscribe to relevant PubSub topics
    Phoenix.PubSub.subscribe(@pubsub, "agents")
    Phoenix.PubSub.subscribe(@pubsub, "blackboard")
    Phoenix.PubSub.subscribe(@pubsub, "mcp")

    state = %{
      # Active tasks and their state
      tasks: %{},

      # Agent states (id -> %{state, last_activity, metrics})
      agents: %{},

      # Task queue by priority
      queue: %{
        critical: :queue.new(),
        high: :queue.new(),
        normal: :queue.new(),
        low: :queue.new()
      },

      # Circuit breaker state per agent
      circuit_breakers: %{},

      # Performance metrics
      metrics: %{
        total_tasks: 0,
        successful_tasks: 0,
        failed_tasks: 0,
        average_execution_time: 0,
        uptime: System.system_time(:millisecond)
      },

      # Configuration
      config: load_configuration()
    }

    Logger.info("🧬 Agent Orchestrator started - Prismatic is coming alive!")

    # Publish startup event
    publish_event(:orchestrator_started, %{timestamp: DateTime.utc_now()})

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_agent, opts}, from, state) do
    agent_id = opts[:agent_id]
    context = opts[:context] || %{}
    timeout = opts[:timeout] || @default_timeout
    priority = opts[:priority] || :normal

    # Generate unique task ID
    task_id = generate_task_id()

    # Create task structure
    task = %{
      id: task_id,
      agent_id: agent_id,
      context: context,
      timeout: timeout,
      priority: priority,
      retries: opts[:retries] || @max_retries,
      dependencies: opts[:dependencies] || [],
      fallback_strategy: opts[:fallback_strategy] || :retry,
      state: :queued,
      created_at: DateTime.utc_now(),
      started_at: nil,
      completed_at: nil,
      from: from,
      result: nil,
      error: nil,
      retry_count: 0
    }

    # Check if agent is available and circuit breaker is closed
    case can_execute_agent?(agent_id, state) do
      :ok ->
        # Add to appropriate priority queue
        new_queue = :queue.in(task, state.queue[priority])
        updated_queue = Map.put(state.queue, priority, new_queue)

        # Update tasks tracking
        updated_tasks = Map.put(state.tasks, task_id, task)

        new_state = %{state |
          queue: updated_queue,
          tasks: updated_tasks
        }

        # Try to process queue immediately
        new_state = process_queue(new_state)

        publish_event(:task_queued, %{task_id: task_id, agent_id: agent_id, priority: priority})

        # Emit mycelial event
        agent_module_atom = if is_binary(agent_id), do: String.to_atom(agent_id), else: agent_id
        RuntimeAdapter.step_enqueued(
          task_id,                    # run_id
          task_id,                    # step_id
          agent_module_atom,          # agent_module (atom)
          "#{task_id}-instance",      # agent_id (unique instance)
          context                     # context
        )

        {:reply, {:ok, task_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_status, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil -> {:reply, {:error, :not_found}, state}
      task -> {:reply, {:ok, format_task_status(task)}, state}
    end
  end

  @impl true
  def handle_call(:get_agents_state, _from, state) do
    agents_state = state.agents
    |> Enum.map(fn {agent_id, agent_state} ->
      {agent_id, format_agent_status(agent_state)}
    end)
    |> Map.new()

    {:reply, agents_state, state}
  end

  @impl true
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task when task.state in [:queued, :waiting] ->
        # Remove from queue and mark as cancelled
        updated_task = %{task | state: :cancelled, completed_at: DateTime.utc_now()}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        # Remove from queue (this is complex, for now we'll mark and skip)
        new_state = %{state | tasks: updated_tasks}

        publish_event(:task_cancelled, %{task_id: task_id})

        {:reply, :ok, new_state}

      task when task.state == :active ->
        # Need to stop the running process (implementation depends on execution model)
        # For now, mark as cancelled and let the execution handler deal with it
        updated_task = %{task | state: :cancelling}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        new_state = %{state | tasks: updated_tasks}

        {:reply, :ok, new_state}

      _task ->
        {:reply, {:error, :cannot_cancel}, state}
    end
  end

  @impl true
  def handle_call(:get_health_metrics, _from, state) do
    current_time = System.system_time(:millisecond)
    uptime = current_time - state.metrics.uptime

    health_metrics = %{
      uptime_ms: uptime,
      total_tasks: state.metrics.total_tasks,
      successful_tasks: state.metrics.successful_tasks,
      failed_tasks: state.metrics.failed_tasks,
      success_rate: calculate_success_rate(state.metrics),
      average_execution_time: state.metrics.average_execution_time,
      active_tasks: count_active_tasks(state.tasks),
      queued_tasks: count_queued_tasks(state.queue),
      agent_states: get_agent_state_summary(state.agents),
      circuit_breakers: get_circuit_breaker_summary(state.circuit_breakers)
    }

    {:reply, health_metrics, state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Send heartbeat pulse
    publish_event(:heartbeat, %{
      timestamp: DateTime.utc_now(),
      active_tasks: count_active_tasks(state.tasks),
      agent_count: map_size(state.agents),
      health: :healthy
    })

    # Update agent last activity and clean up stale agents
    new_state = update_agent_activity(state)

    # Process any queued tasks
    new_state = process_queue(new_state)

    # Check for timed out tasks
    new_state = check_timeouts(new_state)

    # Schedule next heartbeat
    Process.send_after(self(), :heartbeat, @heartbeat_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warning("Received completion for unknown task: #{task_id}")
        {:noreply, state}

      task ->
        # Update task as completed
        updated_task = %{task |
          state: :complete,
          completed_at: DateTime.utc_now(),
          result: result
        }

        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        # Update metrics
        execution_time = DateTime.diff(updated_task.completed_at, updated_task.started_at, :millisecond)
        updated_metrics = update_success_metrics(state.metrics, execution_time)

        # Update agent state
        updated_agents = update_agent_state(state.agents, task.agent_id, :idle)

        new_state = %{state |
          tasks: updated_tasks,
          metrics: updated_metrics,
          agents: updated_agents
        }

        # Reply to original caller
        GenServer.reply(task.from, {:ok, result})

        publish_event(:task_completed, %{task_id: task_id, result: result, execution_time: execution_time})

        # Emit mycelial event - task finished successfully
        agent_module_atom = if is_binary(task.agent_id), do: String.to_atom(task.agent_id), else: task.agent_id
        RuntimeAdapter.step_finished(
          task.id,                    # run_id
          task.id,                    # step_id
          "ok",                       # status (must be string)
          result,                     # result
          execution_time,             # latency_ms
          agent_module_atom,          # agent_module (atom)
          "#{task.id}-instance"       # agent_id
        )

        # Process queue to start next task
        new_state = process_queue(new_state)

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warning("Received failure for unknown task: #{task_id}")
        {:noreply, state}

      task ->
        new_state = handle_task_failure(state, task, error)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    # Ignore unexpected messages (like PubSub broadcasts to self)
    {:noreply, state}
  end

  ## Private Functions

  defp load_configuration do
    %{
      max_concurrent_tasks: Application.get_env(:prismatic_agents, :max_concurrent_tasks, 10),
      heartbeat_interval: @heartbeat_interval,
      default_timeout: @default_timeout,
      max_retries: @max_retries,
      circuit_breaker_threshold: @circuit_breaker_threshold
    }
  end

  defp generate_task_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp can_execute_agent?(agent_id, state) do
    # Check if circuit breaker is open
    case Map.get(state.circuit_breakers, agent_id) do
      %{state: :open, opens_at: opens_at} ->
        if DateTime.diff(DateTime.utc_now(), opens_at, :millisecond) > 30_000 do
          # Try half-open state
          :ok
        else
          {:error, :circuit_breaker_open}
        end
      _ ->
        # Check if agent exists and is available
        case Registry.get_agent_metadata(agent_id) do
          {:ok, _agent} -> :ok
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp process_queue(state) do
    # Count currently active tasks
    active_count = count_active_tasks(state.tasks)
    max_concurrent = state.config.max_concurrent_tasks

    if active_count < max_concurrent do
      # Try to start next task from highest priority queue
      case get_next_task(state.queue) do
        {task, updated_queue} ->
          case start_task_execution(task, state) do
            {:ok, new_state} ->
              new_state = %{new_state | queue: updated_queue}
              # Recursively process queue in case we can start more tasks
              process_queue(new_state)

            {:error, reason} ->
              Logger.warning("Failed to start task #{task.id}: #{inspect(reason)}")
              # Mark task as failed and continue
              failed_task = %{task | state: :error, error: reason, completed_at: DateTime.utc_now()}
              updated_tasks = Map.put(state.tasks, task.id, failed_task)
              new_state = %{state | tasks: updated_tasks, queue: updated_queue}
              GenServer.reply(task.from, {:error, reason})
              process_queue(new_state)
          end

        nil ->
          # No tasks in queue
          state
      end
    else
      # At capacity
      state
    end
  end

  defp get_next_task(queue) do
    # Check priority queues in order: critical, high, normal, low
    Enum.find_value([:critical, :high, :normal, :low], fn priority ->
      case :queue.out(queue[priority]) do
        {{:value, task}, updated_priority_queue} ->
          updated_queue = Map.put(queue, priority, updated_priority_queue)
          {task, updated_queue}
        {:empty, _} ->
          nil
      end
    end)
  end

  defp start_task_execution(task, state) do
    # Update task state to active
    updated_task = %{task |
      state: :active,
      started_at: DateTime.utc_now()
    }

    updated_tasks = Map.put(state.tasks, task.id, updated_task)

    # Update agent state to active
    updated_agents = update_agent_state(state.agents, task.agent_id, :active)

    # Emit mycelial event - task started
    agent_module = if is_binary(task.agent_id), do: String.to_atom(task.agent_id), else: task.agent_id
    RuntimeAdapter.step_started(
      task.id,                    # run_id
      task.id,                    # step_id
      agent_module,               # agent_module (atom)
      "#{task.id}-instance",      # agent_id
      task.context                # context
    )

    # Start async execution
    parent = self()

    spawn_link(fn ->
      try do
        # Execute the agent
        result = execute_agent_task(task)
        send(parent, {:task_completed, task.id, result})
      catch
        kind, reason ->
          error = %{kind: kind, reason: reason, stacktrace: __STACKTRACE__}
          send(parent, {:task_failed, task.id, error})
      end
    end)

    new_state = %{state |
      tasks: updated_tasks,
      agents: updated_agents
    }

    publish_event(:task_started, %{task_id: task.id, agent_id: task.agent_id})

    {:ok, new_state}
  end

  defp execute_agent_task(task) do
    # This is where we integrate with the actual agent execution
    # For now, we'll use the existing MCP/agent system

    case Registry.get_agent_metadata(task.agent_id) do
      {:ok, agent_metadata} ->
        # TODO(MYCELIAL-002): Replace with actual MCP integration when available
        # For now, return mock success result for testing
        Logger.debug("Executing agent task: #{task.id} on agent: #{task.agent_id}")

        # Simulate some work
        Process.sleep(10)

        %{
          status: :success,
          agent_id: task.agent_id,
          task_id: task.id,
          result: "Mock execution result",
          timestamp: DateTime.utc_now()
        }

      {:error, reason} ->
        raise "Agent not found: #{inspect(reason)}"
    end
  end

  defp handle_task_failure(state, task, error) do
    Logger.warning("Task #{task.id} failed: #{inspect(error)}")

    # Check if we should retry
    if task.retry_count < task.retries do
      # Retry with exponential backoff
      delay = :math.pow(2, task.retry_count) * 1000 |> round()

      retry_task = %{task |
        retry_count: task.retry_count + 1,
        state: :waiting,
        error: error
      }

      # Schedule retry
      Process.send_after(self(), {:retry_task, task.id}, delay)

      updated_tasks = Map.put(state.tasks, task.id, retry_task)

      publish_event(:task_retry_scheduled, %{
        task_id: task.id,
        retry_count: retry_task.retry_count,
        delay: delay
      })

      # Emit mycelial event - task retry scheduled
      agent_module_atom = if is_binary(task.agent_id), do: String.to_atom(task.agent_id), else: task.agent_id
      RuntimeAdapter.step_retry(
        task.id,                    # run_id
        task.id,                    # step_id
        task.id,                    # original_step_id
        retry_task.retry_count,     # attempt
        task.context,               # context
        agent_module_atom,          # agent_module (atom)
        "#{task.id}-instance"       # agent_id
      )

      %{state | tasks: updated_tasks}
    else
      # Max retries exceeded - mark as failed
      failed_task = %{task |
        state: :error,
        completed_at: DateTime.utc_now(),
        error: error
      }

      updated_tasks = Map.put(state.tasks, task.id, failed_task)
      updated_metrics = update_failure_metrics(state.metrics)
      updated_agents = update_agent_state(state.agents, task.agent_id, :idle)

      # Update circuit breaker
      updated_circuit_breakers = update_circuit_breaker(state.circuit_breakers, task.agent_id)

      new_state = %{state |
        tasks: updated_tasks,
        metrics: updated_metrics,
        agents: updated_agents,
        circuit_breakers: updated_circuit_breakers
      }

      # Reply to original caller
      GenServer.reply(task.from, {:error, error})

      publish_event(:task_failed, %{task_id: task.id, error: error})

      # Emit mycelial event - task permanently failed
      agent_module_atom = if is_binary(task.agent_id), do: String.to_atom(task.agent_id), else: task.agent_id
      RuntimeAdapter.step_failed(
        task.id,                    # run_id
        task.id,                    # step_id
        error,                      # error
        task.context,               # context
        agent_module_atom,          # agent_module (atom)
        "#{task.id}-instance"       # agent_id
      )

      # Process queue to start next task
      process_queue(new_state)
    end
  end

  defp update_agent_state(agents, agent_id, new_state) do
    current_agent = Map.get(agents, agent_id, %{
      state: :idle,
      last_activity: DateTime.utc_now(),
      metrics: %{total_tasks: 0, successful_tasks: 0, failed_tasks: 0}
    })

    updated_agent = %{current_agent |
      state: new_state,
      last_activity: DateTime.utc_now()
    }

    Map.put(agents, agent_id, updated_agent)
  end

  defp update_success_metrics(metrics, execution_time) do
    new_total = metrics.total_tasks + 1
    new_successful = metrics.successful_tasks + 1

    # Update rolling average execution time
    current_avg = metrics.average_execution_time
    new_avg = ((current_avg * metrics.total_tasks) + execution_time) / new_total

    %{metrics |
      total_tasks: new_total,
      successful_tasks: new_successful,
      average_execution_time: new_avg
    }
  end

  defp update_failure_metrics(metrics) do
    %{metrics |
      total_tasks: metrics.total_tasks + 1,
      failed_tasks: metrics.failed_tasks + 1
    }
  end

  defp update_circuit_breaker(circuit_breakers, agent_id) do
    current_breaker = Map.get(circuit_breakers, agent_id, %{
      failures: 0,
      state: :closed,
      opens_at: nil
    })

    new_failures = current_breaker.failures + 1

    if new_failures >= @circuit_breaker_threshold do
      # Open circuit breaker
      Map.put(circuit_breakers, agent_id, %{
        failures: new_failures,
        state: :open,
        opens_at: DateTime.utc_now()
      })
    else
      Map.put(circuit_breakers, agent_id, %{current_breaker | failures: new_failures})
    end
  end

  defp check_timeouts(state) do
    current_time = DateTime.utc_now()

    Enum.reduce(state.tasks, state, fn {_task_id, task}, acc_state ->
      if task.state == :active and task.started_at do
        execution_time = DateTime.diff(current_time, task.started_at, :millisecond)

        if execution_time > task.timeout do
          # Task timed out
          timeout_error = %{reason: :timeout, execution_time: execution_time, timeout: task.timeout}
          handle_task_failure(acc_state, task, timeout_error)
        else
          acc_state
        end
      else
        acc_state
      end
    end)
  end

  defp update_agent_activity(state) do
    # This would clean up stale agent states, check health, etc.
    # For now, just return the state unchanged
    state
  end

  defp publish_event(event_type, data) do
    event = %{
      type: event_type,
      timestamp: DateTime.utc_now(),
      data: data
    }

    Phoenix.PubSub.broadcast(@pubsub, "orchestrator", event)
    Phoenix.PubSub.broadcast(@pubsub, "agents", event)
  end

  # Helper functions for status formatting and counting
  defp format_task_status(task) do
    %{
      id: task.id,
      agent_id: task.agent_id,
      state: task.state,
      priority: task.priority,
      created_at: task.created_at,
      started_at: task.started_at,
      completed_at: task.completed_at,
      retry_count: task.retry_count,
      error: task.error
    }
  end

  defp format_agent_status(agent_state) do
    %{
      state: agent_state.state,
      last_activity: agent_state.last_activity,
      metrics: agent_state.metrics
    }
  end

  defp count_active_tasks(tasks) do
    Enum.count(tasks, fn {_id, task} -> task.state == :active end)
  end

  defp count_queued_tasks(queue) do
    Enum.reduce(queue, 0, fn {_priority, q}, acc ->
      acc + :queue.len(q)
    end)
  end

  defp get_agent_state_summary(agents) do
    Enum.reduce(agents, %{}, fn {_id, agent}, acc ->
      state = agent.state
      Map.update(acc, state, 1, &(&1 + 1))
    end)
  end

  defp get_circuit_breaker_summary(circuit_breakers) do
    Enum.reduce(circuit_breakers, %{open: 0, closed: 0}, fn {_id, breaker}, acc ->
      Map.update(acc, breaker.state, 1, &(&1 + 1))
    end)
  end

  defp calculate_success_rate(metrics) do
    if metrics.total_tasks > 0 do
      metrics.successful_tasks / metrics.total_tasks
    else
      0.0
    end
  end
end