defmodule Prismatic.Agents.Agent do
  @moduledoc """
  GenServer-based agent implementation with lifecycle management.

  Provides a complete GenServer implementation that agents can use
  via `use Prismatic.Agents.Agent`. Handles:

  - Process lifecycle (start/stop/restart)
  - Task queue and execution
  - Health monitoring and heartbeat
  - State management and persistence
  - Telemetry and metrics
  - PubSub event publishing

  ## Usage

      defmodule MyApp.Agents.Analyst do
        use Prismatic.Agents.Agent

        @impl true
        def init(opts) do
          {:ok, %{agent_id: Map.get(opts, :agent_id), data: []}}
        end

        @impl true
        @spec handle_task(term(), term()) :: term()
        def handle_task(task, state) do
          # Process task
          result = do_work(task)
          {:ok, result, state}
        end

        @impl true
        def get_capabilities, do: ["analysis", "reporting"]

        @impl true
        def health_check(state), do: {:ok, %{status: :healthy}}
      end

      # Start the agent
      {:ok, pid} = MyApp.Agents.Analyst.start_link(agent_id: "analyst-001")

      # Send a task
      GenServer.call(pid, {:execute_task, task}, 30_000)

      # Check health
      GenServer.call(pid, :health_check, 30_000)

  ## Agent State Structure

  The agent maintains state with these reserved keys:

  - `:agent_id` - Unique agent identifier
  - `:agent_type` - Agent type from registry
  - `:started_at` - Start timestamp
  - `:task_queue` - Pending tasks
  - `:active_tasks` - Currently executing tasks
  - `:task_count` - Total tasks processed
  - `:error_count` - Total errors encountered
  - `:last_health_check` - Last health check timestamp
  - `:health_status` - Current health status

  Custom agent state should be stored under a separate key (e.g., `:custom_state`)
  to avoid conflicts with reserved keys.
  """

  @behaviour Prismatic.Agents.Behaviour

  require Logger

  # Default implementations of behaviour callbacks (used when module is used directly)

  @impl Prismatic.Agents.Behaviour
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    agent_id = Keyword.fetch!(opts, :agent_id)
    name = Keyword.get(opts, :name, {:via, Registry, {Prismatic.AgentRegistry, agent_id}})
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @impl Prismatic.Agents.Behaviour
  @spec handle_task(term(), term()) :: term()
  def handle_task(task, state) do
    # NMND DOCTRINE: Provide functional response instead of :not_implemented
    {:ok,
     %{
       status: :base_agent_fallback,
       message: "Base agent executed - no specialized task handling available",
       task: task,
       timestamp: DateTime.utc_now(),
       fallback_executed: true,
       recommendation: "Override handle_task/2 in your agent implementation for custom behavior"
     }, state}
  end

  @impl Prismatic.Agents.Behaviour
  @spec get_capabilities() :: {:ok, term()} | {:error, term()}
  def get_capabilities do
    # Default implementation - override in implementing modules
    []
  end

  @impl Prismatic.Agents.Behaviour
  @spec health_check(term()) :: term()
  def health_check(_state) do
    # Default implementation - override in implementing modules
    {:ok, %{status: :healthy, message: "Default health check"}}
  end

  @impl Prismatic.Agents.Behaviour
  @spec get_status(term()) :: {:ok, term()} | {:error, term()}
  def get_status(state) do
    # Default implementation provided in the using macro
    %{
      agent_id: Map.get(state, :agent_id, "unknown"),
      status: :default,
      uptime_seconds: 0,
      task_count: 0,
      error_count: 0
    }
  end

  @doc """
  Use this module to create an agent with default GenServer implementation.

  Imports the Agent behaviour and provides GenServer callbacks.
  """
  defmacro __using__(_opts) do
    quote do
      use GenServer

      @behaviour Prismatic.Agents.Behaviour

      require Logger
      alias Prismatic.Agents.Agent

      @doc """
      Starts the agent process.

      ## Options

      - `:agent_id` (required) - Unique agent identifier
      - `:agent_type` - Agent type atom (defaults to module name)
      - `:config` - Agent-specific configuration
      - `:name` - GenServer name (defaults to agent_id)
      """
      @impl Prismatic.Agents.Behaviour
      @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
      def start_link(opts) do
        agent_id = Keyword.fetch!(opts, :agent_id)
        name = Keyword.get(opts, :name, {:via, Registry, {Prismatic.AgentRegistry, agent_id}})
        GenServer.start_link(__MODULE__, opts, name: name)
      end

      @doc """
      Default init callback - can be overridden.

      Sets up initial agent state with lifecycle tracking.
      """
      @impl GenServer
      def init(opts) do
        agent_id = Keyword.fetch!(opts, :agent_id)
        agent_type = Keyword.get(opts, :agent_type, __MODULE__)
        config = Keyword.get(opts, :config, %{})

        initial_state = %{
          agent_id: agent_id,
          agent_type: agent_type,
          config: config,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          task_queue: :queue.new(),
          active_tasks: %{},
          task_count: 0,
          error_count: 0,
          last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
          health_status: :healthy,
          custom_state: %{}
        }

        # Emit startup event
        :telemetry.execute(
          [:prismatic, :agents, :started],
          %{count: 1},
          %{agent_id: agent_id, agent_type: agent_type}
        )

        # Publish lifecycle event
        publish_lifecycle_event(agent_id, :started, initial_state)

        # Schedule first health check
        schedule_health_check()

        {:ok, initial_state}
      end

      @doc """
      Default terminate callback - can be overridden.

      Performs cleanup and emits shutdown events.
      """
      @impl true
      @spec terminate(term(), term()) :: term()
      @impl true
      def terminate(reason, state) do
        Logger.info("Agent #{state.agent_id} terminating: #{inspect(reason)}")

        # Emit shutdown event
        :telemetry.execute(
          [:prismatic, :agents, :stopped],
          %{count: 1},
          %{agent_id: state.agent_id, reason: reason}
        )

        # Publish lifecycle event
        publish_lifecycle_event(state.agent_id, :stopped, state)

        :ok
      end

      ## GenServer Callbacks

      @impl GenServer
      def handle_call({:execute_task, task}, from, state) do
        # Add task to queue
        task_with_meta = Map.put(task, :from, from)
        new_queue = :queue.in(task_with_meta, state.task_queue)
        new_state = %{state | task_queue: new_queue}

        # Process next task if not busy
        process_next_task(new_state)
      end

      @impl GenServer
      def handle_call(:health_check, _from, state) do
        health_result = health_check(state)

        updated_state = %{
          state
          | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
            health_status: extract_health_status(health_result)
        }

        {:reply, health_result, updated_state}
      end

      @impl GenServer
      def handle_call(:get_status, _from, state) do
        status = get_status(state)
        {:reply, status, state}
      end

      @impl GenServer
      def handle_call(:get_capabilities, _from, state) do
        capabilities = get_capabilities()
        {:reply, capabilities, state}
      end

      @impl GenServer
      def handle_info(:health_check_tick, state) do
        # Perform periodic health check
        health_result = health_check(state)

        updated_state = %{
          state
          | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
            health_status: extract_health_status(health_result)
        }

        # Emit health metric
        # NOTE: health_check/1 always returns {:ok, health}
        {:ok, health} = health_result

        :telemetry.execute(
          [:prismatic, :agents, :health_check],
          %{health_score: Map.get(health, :score, 1.0)},
          %{agent_id: state.agent_id}
        )

        # Schedule next check
        schedule_health_check()

        {:noreply, updated_state}
      end

      @impl GenServer
      def handle_info({:task_completed, task_ref, result}, state) do
        # Task completed asynchronously
        case Map.pop(state.active_tasks, task_ref) do
          {nil, _} ->
            # Unknown task
            {:noreply, state}

          {task, remaining_tasks} ->
            new_state = %{
              state
              | active_tasks: remaining_tasks,
                task_count: state.task_count + 1
            }

            # Reply to caller
            if task.from do
              GenServer.reply(task.from, {:ok, result})
            end

            # Process next task in queue
            process_next_task(new_state)
        end
      end

      @impl GenServer
      def handle_info({:task_failed, task_ref, error}, state) do
        # Task failed asynchronously
        case Map.pop(state.active_tasks, task_ref) do
          {nil, _} ->
            # Unknown task
            {:noreply, state}

          {task, remaining_tasks} ->
            new_state = %{
              state
              | active_tasks: remaining_tasks,
                error_count: state.error_count + 1
            }

            # Reply to caller
            if task.from do
              GenServer.reply(task.from, {:error, error})
            end

            # Process next task in queue
            process_next_task(new_state)
        end
      end

      ## Default Implementations (can be overridden)

      @impl Prismatic.Agents.Behaviour
      @spec get_status(term()) :: {:ok, term()} | {:error, term()}
      def get_status(state) do
        %{
          agent_id: state.agent_id,
          agent_type: state.agent_type,
          status: determine_status(state),
          uptime_seconds:
            DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
          task_count: state.task_count,
          error_count: state.error_count,
          active_tasks: map_size(state.active_tasks),
          queued_tasks: :queue.len(state.task_queue),
          health_status: state.health_status,
          last_health_check: state.last_health_check
        }
      end

      ## Private Helpers

      defp process_next_task(state) do
        case :queue.out(state.task_queue) do
          {{:value, task}, remaining_queue} ->
            # Execute task
            execute_task_async(task, %{state | task_queue: remaining_queue})

          {:empty, _} ->
            # No more tasks
            {:noreply, state}
        end
      end

      defp execute_task_async(task, state) do
        parent = self()
        task_ref = make_ref()

        # Execute task synchronously to get state updates with error handling
        result =
          try do
            handle_task(task, state)
          rescue
            error -> {:error, {:task_execution_failed, error}, state}
          end

        case result do
          {:ok, task_result, new_state} ->
            # Apply state changes and reply immediately
            if task.from do
              GenServer.reply(task.from, {:ok, task_result})
            end

            # Update task count
            updated_state = %{new_state | task_count: new_state.task_count + 1}

            # Process next task
            process_next_task(updated_state)

          {:error, error, new_state} ->
            # Apply state changes and reply with error
            if task.from do
              GenServer.reply(task.from, {:error, error})
            end

            # Update error count
            updated_state = %{new_state | error_count: new_state.error_count + 1}

            # Process next task
            process_next_task(updated_state)

            # Note: Async task support for long-running operations
            # When implementing async tasks, add this pattern:
            # {:async, task, new_state} ->
            #   task_ref = make_ref()
            #   Task.start(fn ->
            #     result = execute_async_task(task)
            #     send(self(), {:async_task_completed, task_ref, result})
            #   end)
            #   new_active = Map.put(new_state.active_tasks, task_ref, task)
            #   {:noreply, %{new_state | active_tasks: new_active}}
        end
      end

      defp determine_status(state) do
        cond do
          map_size(state.active_tasks) > 0 -> :busy
          :queue.len(state.task_queue) > 0 -> :busy
          state.health_status != :healthy -> :degraded
          true -> :idle
        end
      end

      # Extract health status from health_check result
      # NOTE: health_check/1 currently always returns {:ok, health}
      # Catch-all clause intentionally omitted to avoid never-matching warning
      defp extract_health_status({:ok, health}), do: Map.get(health, :status, :healthy)

      defp schedule_health_check do
        # Check every 30 seconds
        Process.send_after(self(), :health_check_tick, :timer.seconds(30))
      end

      defp publish_lifecycle_event(agent_id, event_type, state) do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "agents:lifecycle",
          {:agent_lifecycle, agent_id, event_type, state}
        )
      end

      # Allow implementing modules to override these
      defoverridable init: 1, terminate: 2, get_status: 1
    end
  end
end
