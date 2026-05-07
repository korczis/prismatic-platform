defmodule PrismaticAgents.Agent do
  @moduledoc """
  Base behavior for all Prismatic agents.

  Provides the foundational GenServer-based runtime for agents with:
  - Task execution and coordination
  - Performance monitoring and telemetry
  - Auto-refinement capabilities
  - Mycelial network integration
  - MCP protocol support

  ## Usage

      defmodule MyAgent do
        use PrismaticAgents.Agent

        @impl true
        def init(opts) do
          state = %{
            agent_id: Map.get(opts, :agent_id),
            capabilities: [:analysis, :coordination]
          }
          {:ok, state}
        end

        @spec handle_task(term(), term()) :: {:ok, term(), term()} | {:error, term(), term()}
        def handle_task({:analyze, data}, state) do
          result = perform_analysis(data)
          {:ok, result, state}
        end
      end

  ## Callbacks

  - `init/1` - Initialize agent state
  - `handle_task/2` - Execute agent-specific tasks
  - `handle_coordination/2` - Handle coordination requests from other agents
  - `terminate/2` - Cleanup when agent stops
  """

  @type agent_id :: String.t() | atom()
  @type task :: term()
  @type state :: map()
  @type result :: term()

  @callback init(opts :: keyword()) :: {:ok, state()} | {:error, term()}
  @callback handle_task(task(), state()) :: {:ok, result(), state()} | {:error, term(), state()}
  @callback handle_coordination(term(), state()) :: {:ok, term(), state()} | {:error, term()}
  @callback terminate(reason :: term(), state()) :: :ok

  @optional_callbacks handle_coordination: 2, terminate: 2

  defmacro __using__(_opts) do
    quote do
      use GenServer

      alias PrismaticAgents.{MCP, Mycelium, Registry, Telemetry}

      require Logger

      # Client API

      @doc """
      Starts the agent.
      """
      @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
      def start_link(opts \\ []) do
        agent_id = Keyword.get(opts, :agent_id, default_agent_id())
        GenServer.start_link(__MODULE__, opts, name: via_tuple(agent_id))
      end

      @doc """
      Executes a task on the agent.
      """
      @spec execute_task(term(), term(), term()) :: term()
      def execute_task(agent_id, task, timeout \\ 30_000) do
        GenServer.call(via_tuple(agent_id), {:execute_task, task}, timeout)
      end

      @doc """
      Requests coordination with another agent.
      """
      @spec coordinate(term(), term()) :: term()
      def coordinate(agent_id, request) do
        GenServer.call(via_tuple(agent_id), {:coordinate, request}, 10_000)
      end

      @doc """
      Gets the current state of the agent (for monitoring/debugging).
      """
      @spec get_state(term()) :: {:ok, term()} | {:error, term()}
      def get_state(agent_id) do
        GenServer.call(via_tuple(agent_id), :get_state, 5_000)
      end

      @doc """
      Gets performance metrics for the agent.
      """
      @spec get_metrics(term()) :: {:ok, term()} | {:error, term()}
      def get_metrics(agent_id) do
        GenServer.call(via_tuple(agent_id), :get_metrics, 5_000)
      end

      # Server Callbacks

      @impl GenServer
      def init(opts) do
        agent_id = Keyword.get(opts, :agent_id, default_agent_id())

        # Register agent in the registry
        Registry.register_agent(agent_id, %{
          module: __MODULE__,
          capabilities: Keyword.get(opts, :capabilities, []),
          status: :active,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

        # Initialize telemetry
        Telemetry.agent_started(agent_id)

        # Call implementation-specific init
        case __MODULE__.init(opts) do
          {:ok, state} ->
            # Announce to mycelial network
            Mycelium.announce_agent(agent_id, state)

            {:ok, Map.put(state, :_agent_id, agent_id)}

          error ->
            error
        end
      end

      @impl GenServer
      def handle_call({:execute_task, task}, _from, state) do
        agent_id = state._agent_id
        start_time = System.monotonic_time()

        # Execute task with telemetry
        result =
          Telemetry.span([:agent, :task, :execute], %{agent_id: agent_id}, fn ->
            case __MODULE__.handle_task(task, state) do
              {:ok, result, new_state} ->
                duration = System.monotonic_time() - start_time
                Telemetry.task_completed(agent_id, duration, :success)
                {{:ok, result}, new_state}

              {:error, reason, new_state} ->
                duration = System.monotonic_time() - start_time
                Telemetry.task_completed(agent_id, duration, :error)
                Logger.error("Task failed: #{inspect(reason)}")
                {{:error, reason}, new_state}
            end
          end)

        case result do
          {{:ok, task_result}, new_state} ->
            {:reply, {:ok, task_result}, new_state}

          {{:error, reason}, new_state} ->
            {:reply, {:error, reason}, new_state}
        end
      end

      @impl GenServer
      def handle_call({:coordinate, request}, _from, state) do
        if function_exported?(__MODULE__, :handle_coordination, 2) do
          # handle_coordination/2 returns coordination result
          case __MODULE__.handle_coordination(request, state) do
            {:ok, result, new_state} -> {:reply, {:ok, result}, new_state}
            {:error, reason} -> {:reply, {:error, reason}, state}
          end
        else
          {:reply, {:error, :coordination_not_supported}, state}
        end
      end

      @impl GenServer
      def handle_call(:get_state, _from, state) do
        {:reply, {:ok, state}, state}
      end

      @impl GenServer
      def handle_call(:get_metrics, _from, state) do
        agent_id = state._agent_id
        metrics = Telemetry.get_agent_metrics(agent_id)
        {:reply, {:ok, metrics}, state}
      end

      @impl GenServer
      @spec terminate(term(), term()) :: term()
      @impl true
      def terminate(reason, state) do
        agent_id = state._agent_id

        # Call implementation-specific terminate if defined
        if function_exported?(__MODULE__, :terminate, 2) do
          __MODULE__.terminate(reason, state)
        end

        # Unregister from registry
        Registry.unregister_agent(agent_id)

        # Announce departure from mycelial network
        Mycelium.agent_departing(agent_id)

        # Record telemetry
        Telemetry.agent_stopped(agent_id, reason)

        :ok
      end

      # Helper functions

      defp via_tuple(agent_id) do
        {:via, PrismaticAgents.Registry, {__MODULE__, agent_id}}
      end

      defp default_agent_id do
        __MODULE__
        |> Module.split()
        |> List.last()
        |> Macro.underscore()
        |> String.replace("_", "-")
      end

      # Default implementations (can be overridden)

      @impl GenServer
      def terminate(_reason, _state), do: :ok

      defoverridable terminate: 2
    end
  end
end
