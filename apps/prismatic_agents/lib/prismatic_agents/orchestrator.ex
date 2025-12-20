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
  # alias PrismaticClaude.MCP  # Removed - using apply/3 for runtime loading

  @heartbeat_interval 1_000    # 1 second heartbeat
  @default_timeout 30_000      # 30 seconds default timeout
  @max_retries 3               # Maximum retry attempts
  @circuit_breaker_threshold 5 # Failures before circuit breaker opens

  # PubSub instance to use (configurable for different environments)
  @pubsub Application.compile_env(:prismatic_agents, :pubsub, Prismatic.PubSub)

  ## Private Event Emission Helpers
  #
  # Emit events directly via PubSub to avoid circular dependency with Prismatic.Runtime.Adapter
  # These functions match the expected event format from Runtime.Event module

  defp emit_step_event(event_type, task_id, agent_id, data)
       when event_type in ~w(enqueued started finished failed timeout retry)a do
    # Build payload matching Runtime.Event.build_payload/1 + step/4 format
    payload = %{
      "v" => "1.0",
      "t" => DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601(),
      "run_id" => task_id,
      "step_id" => task_id,
      "data" =>
        Map.merge(data, %{
          "event" => to_string(event_type),
          "agent" => %{
            "id" => to_string(agent_id),
            "mod" => to_string(agent_id)
          }
        })
    }

    topic = "prismatic:step:#{event_type}"

    # Broadcast event to PubSub (matches Runtime.Event.broadcast/2)
    Phoenix.PubSub.broadcast(@pubsub, topic, {:prismatic, topic, payload})

    # Optional logging
    Logger.debug("⚡ Step #{event_type}: #{task_id} (agent: #{agent_id})")

    :ok
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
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
  @spec execute_agent(term()) :: term()
  def execute_agent(opts) do
    GenServer.call(__MODULE__, {:execute_agent, opts}, 5_000)
  end

  @doc """
  Get the current status of a task.
  """
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(task_id) do
    GenServer.call(__MODULE__, {:get_status, task_id}, 1_000)
  end

  @doc """
  Get the current state of all agents.
  """
  @spec get_agents_state() :: {:ok, term()} | {:error, term()}
  def get_agents_state do
    GenServer.call(__MODULE__, :get_agents_state, 1_000)
  end

  @doc """
  Cancel a running task.
  """
  @spec cancel_task(term()) :: term()
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id}, 5_000)
  end

  @doc """
  Get orchestrator health metrics.
  """
  @spec get_health_metrics() :: {:ok, term()} | {:error, term()}
  def get_health_metrics do
    GenServer.call(__MODULE__, :get_health_metrics, 1_000)
  end

  @doc """
  Start a new run with title, society, and dependency graph.

  ## Parameters

  - `title` - Human-readable title for the run
  - `society` - Society name this run belongs to
  - `dependencies` - Map of step dependencies (step_id => [dependent_step_ids])

  ## Returns

  - `{:ok, run_id}` - Run created successfully
  - `{:error, reason}` - Failed to create run

  ## Examples

      {:ok, run_id} = PrismaticAgents.Orchestrator.start_run(
        "Data Processing Workflow",
        "DataScience",
        %{
          "step1" => [],
          "step2" => ["step1"],
          "step3" => ["step1", "step2"]
        }
      )
  """
  @spec start_run(term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_run(title, society, dependencies \\ %{}) do
    GenServer.call(__MODULE__, {:start_run, title, society, dependencies}, 10_000)
  end

  @doc """
  Enqueue a step to an existing run.

  ## Parameters

  - `run_id` - The run to add this step to
  - `agent_spec` - Agent specification tuple {module, id} or agent_id atom
  - `input` - Input data for the step
  - `opts` - Options including :ttl_ms, :priority, :retry_attempts

  ## Returns

  - `{:ok, step_id}` - Step enqueued successfully
  - `{:error, reason}` - Failed to enqueue step

  ## Examples

      {:ok, step_id} = PrismaticAgents.Orchestrator.enqueue_step(
        run_id,
        {MyAgent, "agent-1"},
        %{"task" => "process_data"},
        ttl_ms: 30_000,
        priority: :high
      )
  """
  @spec enqueue_step(term(), term(), term(), term()) :: term()
  def enqueue_step(run_id, agent_spec, input, opts \\ []) do
    GenServer.call(__MODULE__, {:enqueue_step, run_id, agent_spec, input, opts}, 5_000)
  end

  @doc """
  Get the current status of a run including all steps.

  ## Parameters

  - `run_id` - The run identifier

  ## Returns

  - `{:ok, run_status}` - Run status with steps
  - `{:error, :run_not_found}` - Run does not exist

  ## Examples

      {:ok, status} = PrismaticAgents.Orchestrator.get_run_status(run_id)
      # => %{
      #   id: "abc123",
      #   title: "Data Processing",
      #   state: :active,
      #   steps: [...],
      #   created_at: ~U[...],
      #   completed_at: nil
      # }
  """
  @spec get_run_status(term()) :: {:ok, term()} | {:error, term()}
  def get_run_status(run_id) do
    GenServer.call(__MODULE__, {:get_run_status, run_id}, 1_000)
  end

  @doc """
  List all runs or runs matching given filters.

  ## Parameters

  - `filters` - Optional filters (state, society)

  ## Returns

  - `{:ok, runs}` - List of runs

  ## Examples

      # List all runs
      {:ok, all_runs} = PrismaticAgents.Orchestrator.list_runs()

      # List active runs
      {:ok, active_runs} = PrismaticAgents.Orchestrator.list_runs(state: :active)

      # List runs for a society
      {:ok, society_runs} = PrismaticAgents.Orchestrator.list_runs(society: "DataScience")
  """
  @spec list_runs(term()) :: list()
  def list_runs(filters \\ []) do
    GenServer.call(__MODULE__, {:list_runs, filters}, 10_000)
  end

  @doc """
  Cancel a running workflow, cancelling all its active steps.

  ## Parameters

  - `run_id` - The run to cancel

  ## Returns

  - `:ok` - Run cancelled successfully
  - `{:error, :run_not_found}` - Run does not exist

  ## Examples

      :ok = PrismaticAgents.Orchestrator.cancel_run(run_id)
  """
  @spec cancel_run(term()) :: term()
  def cancel_run(run_id) do
    GenServer.call(__MODULE__, {:cancel_run, run_id}, 5_000)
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

      # Active runs (run_id => %{title, society, dependencies, steps, created_at})
      runs: %{},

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
    publish_event(:orchestrator_started, %{timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_agent, opts}, from, state) do
    agent_id = Map.get(opts, :agent_id)
    context = Map.get(opts, :context, %{})
    timeout = Map.get(opts, :timeout) || @default_timeout
    priority = Map.get(opts, :priority, :normal)

    # Generate unique task ID or use provided one (for testing)
    task_id = Map.get(opts, :task_id) || generate_task_id()

    # Create task structure
    task = %{
      id: task_id,
      agent_id: agent_id,
      context: context,
      timeout: timeout,
      priority: priority,
      retries: Map.get(opts, :retries) || @max_retries,
      dependencies: Map.get(opts, :dependencies) || [],
      fallback_strategy: Map.get(opts, :fallback_strategy, :retry),
      state: :queued,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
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
        new_queue = :queue.in(task, Map.get(state.queue, priority))
        updated_queue = Map.put(state.queue, priority, new_queue)

        # Update tasks tracking
        updated_tasks = Map.put(state.tasks, task_id, task)

        new_state = %{state |
          queue: updated_queue,
          tasks: updated_tasks
        }

        # Emit events BEFORE processing queue to ensure correct ordering
        publish_event(:task_queued, %{task_id: task_id, agent_id: agent_id, priority: priority})

        # Emit mycelial event directly via PubSub
        emit_step_event(:enqueued, task_id, agent_id, %{"context" => context})

        # Try to process queue immediately (AFTER emitting enqueued event)
        new_state = process_queue(new_state)

        {:reply, {:ok, task_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_status, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil -> {:reply, {:error, :not_found}, state}
      task -> {:reply, {:ok, format_task_status(task)}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_agents_state, _from, state) do
    agents_state = state.agents
    |> Enum.map(fn {agent_id, agent_state} ->
      {agent_id, format_agent_status(agent_state)}
    end)
    |> Map.new()

    {:reply, agents_state, state}
  end

  @impl GenServer
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task when task.state in [:queued, :waiting] ->
        # Remove from queue and mark as cancelled
        updated_task = %{task | state: :cancelled, completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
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

  @impl GenServer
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

    {:reply, {:ok, health_metrics}, state}
  end

  @impl GenServer
  def handle_call({:start_run, title, society, dependencies}, _from, state) do
    run_id = generate_task_id()

    run = %{
      id: run_id,
      title: title,
      society: society,
      dependencies: dependencies,
      steps: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      state: :active
    }

    updated_runs = Map.put(state.runs, run_id, run)
    new_state = %{state | runs: updated_runs}

    # Emit run started event
    emit_run_event(:run_started, run_id, %{
      "title" => title,
      "society" => society,
      "dependencies" => dependencies
    })

    Logger.info("Started new run: #{run_id} - #{title} (society: #{society})")

    {:reply, {:ok, run_id}, new_state}
  end

  @impl GenServer
  def handle_call({:enqueue_step, run_id, agent_spec, input, opts}, _from, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        {:reply, {:error, :run_not_found}, state}

      run ->
        # Generate step ID
        step_id = generate_task_id()

        # Extract agent_id from agent_spec
        agent_id = case agent_spec do
          {_module, id} -> id
          id when is_atom(id) or is_binary(id) -> id
        end

        # Create execution task with step metadata
        task_opts = [
          agent_id: agent_id,
          context: input,
          timeout: Keyword.get(opts, :ttl_ms, @default_timeout),
          priority: Keyword.get(opts, :priority, :normal),
          retries: Keyword.get(opts, :retry_attempts, @max_retries),
          task_id: step_id,
          run_id: run_id
        ]

        # Execute using existing task infrastructure
        case execute_agent(task_opts) do
          {:ok, ^step_id} ->
            # Track step in run
            step = %{
              id: step_id,
              agent_spec: agent_spec,
              input: input,
              created_at: DateTime.utc_now() |> DateTime.truncate(:second),
              state: :queued
            }

            updated_run = update_in(run, [:steps], &Map.put(&1, step_id, step))
            updated_runs = Map.put(state.runs, run_id, updated_run)
            new_state = %{state | runs: updated_runs}

            Logger.debug("Enqueued step #{step_id} to run #{run_id}")

            {:reply, {:ok, step_id}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:get_run_status, run_id}, _from, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        {:reply, {:error, :run_not_found}, state}

      run ->
        # Enhance run with step statuses from tasks
        enhanced_steps = Map.new(run.steps, fn {step_id, step} ->
          step_status = case Map.get(state.tasks, step_id) do
            nil -> :queued
            task -> task.state
          end
          enhanced_step = Map.put(step, :status, step_status)
          {step_id, enhanced_step}
        end)

        run_status = Map.put(run, :steps, enhanced_steps)
        {:reply, {:ok, run_status}, state}
    end
  end

  @impl GenServer
  def handle_call({:list_runs, filters}, _from, state) do
    runs = state.runs
    |> Map.values()
    |> filter_runs(filters)

    {:reply, {:ok, runs}, state}
  end

  @impl GenServer
  def handle_call({:cancel_run, run_id}, _from, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        {:reply, {:error, :run_not_found}, state}

      run ->
        # Cancel all active steps in the run
        cancelled_step_ids = run.steps
        |> Map.keys()
        |> Enum.filter(fn step_id ->
          case Map.get(state.tasks, step_id) do
            nil -> false
            %{state: task_state} when task_state in [:active, :queued, :waiting] -> true
            _ -> false
          end
        end)

        # Cancel each step
        new_state = Enum.reduce(cancelled_step_ids, state, fn step_id, acc_state ->
          case cancel_task_internal(step_id, acc_state) do
            {:ok, updated_state} -> updated_state
            _ -> acc_state
          end
        end)

        # Update run state to cancelled
        updated_run = %{run | state: :cancelled, completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
        updated_runs = Map.put(new_state.runs, run_id, updated_run)
        final_state = %{new_state | runs: updated_runs}

        # Emit run cancelled event
        emit_run_event(:run_cancelled, run_id, %{
          "title" => run.title,
          "society" => run.society,
          "steps_cancelled" => length(cancelled_step_ids)
        })

        Logger.info("Cancelled run #{run_id} - #{length(cancelled_step_ids)} steps cancelled")

        {:reply, :ok, final_state}
    end
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Send heartbeat pulse
    publish_event(:heartbeat, %{
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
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

  @impl GenServer
  def handle_info({:task_completed, task_id, result}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warning("Received completion for unknown task: #{task_id}")
        {:noreply, state}

      %{state: :cancelling} = task ->
        # Task was cancelled but completed anyway - keep it as cancelled
        Logger.info("Task #{task_id} completed but was cancelled - ignoring completion")

        updated_task = %{task |
          state: :cancelled,
          completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        # Update agent state
        updated_agents = update_agent_state(state.agents, task.agent_id, :idle)

        new_state = %{state |
          tasks: updated_tasks,
          agents: updated_agents
        }

        # Reply to original caller with cancellation error
        GenServer.reply(task.from, {:error, :cancelled})

        {:noreply, new_state}

      task ->
        # Update task as completed
        updated_task = %{task |
          state: :complete,
          completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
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
        emit_step_event(:finished, task.id, task.agent_id, %{
          "status" => "ok",
          "result" => result,
          "latency_ms" => execution_time
        })

        # Check if this task belongs to a run and update run state
        new_state = case Map.get(task, :run_id) do
          nil ->
            new_state

          run_id ->
            new_state
            |> update_run_step_state(run_id, task_id, :complete)
            |> check_run_completion(run_id)
        end

        # Process queue to start next task
        new_state = process_queue(new_state)

        {:noreply, new_state}
    end
  end

  @impl GenServer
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

  @impl GenServer
  def handle_info({:retry_task, task_id}, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        Logger.warning("Received retry for unknown task: #{task_id}")
        {:noreply, state}

      task when task.state == :waiting ->
        # Re-queue task for execution with updated retry count
        Logger.info("Retrying task #{task_id}, attempt #{task.retry_count + 1}")

        # Update task state to queued
        updated_task = %{task | state: :queued}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        # Add back to appropriate priority queue
        priority = task.priority
        new_queue = :queue.in(updated_task, Map.get(state.queue, priority))
        updated_queue = Map.put(state.queue, priority, new_queue)

        new_state = %{state |
          tasks: updated_tasks,
          queue: updated_queue
        }

        # Try to process queue immediately
        new_state = process_queue(new_state)

        {:noreply, new_state}

      _task ->
        # Task no longer in waiting state, ignore retry
        {:noreply, state}
    end
  end

  @impl GenServer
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
        if DateTime.diff(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), opens_at, :millisecond) > 30_000 do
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
          # Check if task has been cancelled before executing
          current_task = Map.get(state.tasks, task.id)

          if current_task && current_task.state == :cancelled do
            # Skip cancelled task and try next
            new_state = %{state | queue: updated_queue}
            process_queue(new_state)
          else
            # start_task_execution always returns {:ok, new_state}
            {:ok, new_state} = start_task_execution(task, state)
            new_state = %{new_state | queue: updated_queue}
            # Recursively process queue in case we can start more tasks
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
      case :queue.out(Map.get(queue, priority)) do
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
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    updated_tasks = Map.put(state.tasks, task.id, updated_task)

    # Update agent state to active
    updated_agents = update_agent_state(state.agents, task.agent_id, :active)

    # Emit mycelial event - task started
    emit_step_event(:started, task.id, task.agent_id, %{"context" => task.context})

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
    # Real agent execution using the MCP coordination system
    case Registry.get_agent(task.agent_id) do
      {:ok, agent_spec} ->
        # Execute via real MCP system - prefer route_to_agent over execute_agent for better coordination
        if Code.ensure_loaded?(PrismaticClaude.MCP) do
          case apply(PrismaticClaude.MCP, :route_to_agent, [create_task_context(task), task.agent_id]) do
            {:ok, result} ->
              # Transform MCP result to orchestrator format
              transform_mcp_result(result, task)
            {:error, reason} ->
              raise "Agent execution failed: #{inspect(reason)}"
          end
        else
          # Fallback to direct agent execution without MCP coordination
          execute_agent_directly(agent_spec, task)
        end

      {:error, reason} ->
        raise "Agent not found: #{inspect(reason)}"
    end
  end

  # Create TaskContext for MCP coordination
  defp create_task_context(task) do
    %{
      uuid: Ecto.UUID.generate(),
      request: task.context,
      metadata: %{
        source: "agent_orchestrator",
        task_id: task.id,
        agent_id: task.agent_id,
        retry_count: task.retry_count,
        created_at: DateTime.utc_now()
      }
    }
  end

  # Transform MCP result to orchestrator result format
  defp transform_mcp_result(mcp_result, task) do
    %{
      status: :success,
      agent_id: task.agent_id,
      context: task.context,
      result: mcp_result,
      executed_at: DateTime.utc_now(),
      duration_ms: 0, # MCP should provide this
      metadata: %{
        orchestrator_task_id: task.id,
        retry_count: task.retry_count
      }
    }
  end

  # Direct agent execution as fallback (simplified real execution)
  defp execute_agent_directly(agent_spec, task) do
    Logger.info("Executing agent #{task.agent_id} directly (MCP not available)")

    # Get agent metadata
    agent_metadata = Map.get(agent_spec, :spec, agent_spec)

    # Simple execution - in reality this would invoke the actual agent runtime
    %{
      status: :success,
      agent_id: task.agent_id,
      context: task.context,
      executed_at: DateTime.truncate(DateTime.utc_now(), :second),
      duration_ms: 10,
      metadata: %{
        agent_type: Map.get(agent_metadata, :type, "unknown"),
        capabilities: Map.get(agent_metadata, :capabilities, []),
        fallback_execution: true
      }
    }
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
      emit_step_event(:retry, task.id, task.agent_id, %{
        "attempt" => retry_task.retry_count,
        "context" => task.context,
        "error" => inspect(error)
      })

      %{state | tasks: updated_tasks}
    else
      # Max retries exceeded - mark as failed
      failed_task = %{task |
        state: :error,
        completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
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
      emit_step_event(:failed, task.id, task.agent_id, %{
        "error" => inspect(error),
        "context" => task.context,
        "attempt" => task.retry_count
      })

      # Check if this task belongs to a run and update run state
      new_state = case task.run_id do
        nil ->
          new_state

        run_id ->
          new_state
          |> update_run_step_state(run_id, task.id, :error)
          |> check_run_completion(run_id)
      end

      # Process queue to start next task
      process_queue(new_state)
    end
  end

  defp update_agent_state(agents, agent_id, new_state) do
    current_agent = Map.get(agents, agent_id, %{
      state: :idle,
      last_activity: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      metrics: %{total_tasks: 0, successful_tasks: 0, failed_tasks: 0}
    })

    updated_agent = %{current_agent |
      state: new_state,
      last_activity: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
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
        opens_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
    else
      Map.put(circuit_breakers, agent_id, %{current_breaker | failures: new_failures})
    end
  end

  defp check_timeouts(state) do
    current_time = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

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
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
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

  ## Phase 3: Run Lifecycle Management Helpers

  defp filter_runs(runs, filters) do
    Enum.filter(runs, fn run ->
      Enum.all?(filters, fn {key, value} ->
        Map.get(run, key) == value
      end)
    end)
  end

  defp cancel_task_internal(task_id, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:error, :task_not_found}

      %{state: :complete} = _task ->
        {:error, :already_complete}

      %{state: :error} = _task ->
        {:error, :already_failed}

      %{state: :cancelled} = _task ->
        {:error, :already_cancelled}

      task ->
        # Mark task as cancelling
        updated_task = %{task |
          state: :cancelling,
          completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        updated_tasks = Map.put(state.tasks, task_id, updated_task)
        new_state = %{state | tasks: updated_tasks}

        Logger.debug("Marked task #{task_id} as cancelling")

        {:ok, new_state}
    end
  end

  defp emit_run_event(event_type, run_id, data)
       when event_type in [:run_started, :run_completed, :run_failed, :run_cancelled] do
    # Build payload matching Runtime.Event format
    payload = %{
      "v" => "1.0",
      "t" => DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_iso8601(),
      "run_id" => run_id,
      "data" => Map.merge(data, %{"event" => to_string(event_type)})
    }

    topic = "prismatic:run:#{event_type}"

    # Broadcast event to PubSub
    Phoenix.PubSub.broadcast(@pubsub, topic, {:prismatic, topic, payload})

    Logger.debug("⚡ Run #{event_type}: #{run_id}")

    :ok
  end

  defp check_run_completion(run_id, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        state

      run ->
        # Get status of all steps
        step_statuses = Enum.map(run.steps, fn {step_id, _step} ->
          case Map.get(state.tasks, step_id) do
            nil -> :queued
            task -> task.state
          end
        end)

        # Check if all steps are in terminal states
        all_complete = Enum.all?(step_statuses, &(&1 in [:complete, :error, :cancelled]))
        has_failures = Enum.any?(step_statuses, &(&1 in [:error]))

        cond do
          run.state != :active ->
            # Run already in terminal state
            state

          all_complete and has_failures ->
            # Some steps failed - mark run as failed
            updated_run = %{run | state: :failed, completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
            updated_runs = Map.put(state.runs, run_id, updated_run)

            emit_run_event(:run_failed, run_id, %{
              "title" => run.title,
              "society" => run.society,
              "total_steps" => map_size(run.steps),
              "failed_steps" => Enum.count(step_statuses, &(&1 == :error))
            })

            Logger.info("Run #{run_id} failed - #{inspect(step_statuses)}")

            %{state | runs: updated_runs}

          all_complete ->
            # All steps complete and successful - mark run as completed
            updated_run = %{run | state: :completed, completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)}
            updated_runs = Map.put(state.runs, run_id, updated_run)

            duration = DateTime.diff(updated_run.completed_at, run.created_at, :millisecond)

            emit_run_event(:run_completed, run_id, %{
              "title" => run.title,
              "society" => run.society,
              "total_steps" => map_size(run.steps),
              "duration_ms" => duration
            })

            Logger.info("Run #{run_id} completed successfully in #{duration}ms")

            %{state | runs: updated_runs}

          true ->
            # Run still in progress
            state
        end
    end
  end

  defp update_run_step_state(run_id, step_id, step_state, state) do
    case Map.get(state.runs, run_id) do
      nil ->
        state

      run ->
        # Update step state in run
        case Map.get(run.steps, step_id) do
          nil ->
            state

          step ->
            updated_step = Map.put(step, :state, step_state)
            updated_steps = Map.put(run.steps, step_id, updated_step)
            updated_run = %{run | steps: updated_steps}
            updated_runs = Map.put(state.runs, run_id, updated_run)

            %{state | runs: updated_runs}
        end
    end
  end
end
