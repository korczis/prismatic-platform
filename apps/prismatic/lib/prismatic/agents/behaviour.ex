defmodule Prismatic.Agents.Behaviour do
  @moduledoc """
  Behaviour specification for all agents in the Prismatic Platform.

  Defines the contract that all agent implementations must follow,
  including lifecycle management, task execution, health monitoring,
  and capability discovery.

  ## Agent Lifecycle

  1. **Initialization** - Agent process starts via `start_link/1`
  2. **Active** - Agent processes tasks via `handle_task/2`
  3. **Monitoring** - Regular health checks via `health_check/1`
  4. **Termination** - Graceful shutdown on supervisor termination

  ## Callback Requirements

  All agent implementations must implement these callbacks:

  - `start_link/1` - Start the agent GenServer
  - `handle_task/2` - Execute assigned tasks
  - `get_capabilities/0` - Return agent capabilities
  - `health_check/1` - Report agent health status
  - `get_status/1` - Return current agent status

  ## Example Implementation

      defmodule MyApp.Agents.DataAnalyst do
        use Prismatic.Agents.Agent

        @impl true
        def init(opts) do
          state = %{
            agent_id: Keyword.fetch!(opts, :agent_id),
            capabilities: ["data_analysis", "statistics"],
            tasks_completed: 0
          }
          {:ok, state}
        end

        @impl true
        def handle_task(task, state) do
          result = analyze_data(task.payload)
          new_state = update_in(state, [:tasks_completed], &(&1 + 1))
          {:ok, result, new_state}
        end

        @impl true
        def get_capabilities do
          ["data_analysis", "statistics", "visualization"]
        end

        @impl true
        def health_check(state) do
          {:ok, %{
            status: :healthy,
            uptime: compute_uptime(state),
            tasks_completed: state.tasks_completed
          }}
        end
      end

  """

  @doc """
  Starts the agent process and links it to the calling process.

  The agent will be registered in the agent registry and supervised
  by the DynamicSupervisor.

  ## Options

  - `:agent_id` (required) - Unique identifier for this agent
  - `:config` - Agent-specific configuration map
  - `:name` - Optional name for the GenServer

  ## Returns

  - `{:ok, pid}` - Successfully started
  - `{:error, reason}` - Failed to start
  """
  @callback start_link(opts :: keyword()) :: {:ok, pid()} | {:error, term()}

  @doc """
  Handles task execution for the agent.

  Tasks are structured as maps with at minimum:
  - `:id` - Unique task identifier
  - `:type` - Task type atom
  - `:payload` - Task-specific data

  ## Arguments

  - `task` - Task map with `:id`, `:type`, `:payload`
  - `state` - Current agent state

  ## Returns

  - `{:ok, result, new_state}` - Task completed successfully
  - `{:error, reason, new_state}` - Task failed
  - `{:async, task_ref, new_state}` - Task running asynchronously
  """
  @callback handle_task(task :: map(), state :: map()) ::
              {:ok, result :: term(), new_state :: map()}
              | {:error, reason :: term(), new_state :: map()}
              | {:async, task_ref :: reference(), new_state :: map()}

  @doc """
  Returns list of capabilities this agent provides.

  Capabilities are atoms or strings representing what the agent can do.
  Used for capability-based task routing and agent discovery.

  ## Examples

      get_capabilities()
      => ["osint", "web_scraping", "data_analysis"]

  """
  @callback get_capabilities() :: [String.t() | atom()]

  @doc """
  Performs health check on the agent.

  Returns current health status including metrics like:
  - Overall status (:healthy, :degraded, :unhealthy)
  - Resource usage (memory, CPU)
  - Task queue depth
  - Error rates

  ## Arguments

  - `state` - Current agent state

  ## Returns

  - `{:ok, health_map}` - Health check succeeded
  - `{:error, reason}` - Health check failed
  """
  @callback health_check(state :: map()) ::
              {:ok, health :: map()} | {:error, reason :: term()}

  @doc """
  Gets current status of the agent.

  Returns detailed status information including:
  - Current state (:idle, :busy, :error)
  - Active tasks count
  - Uptime
  - Recent errors

  ## Arguments

  - `state` - Current agent state

  ## Returns

  Status map with agent state information
  """
  @callback get_status(state :: map()) :: map()

  @doc """
  Optional callback for custom initialization logic.

  Called after GenServer initialization but before agent becomes active.
  Useful for setting up external connections, loading data, etc.

  ## Arguments

  - `opts` - Initialization options

  ## Returns

  - `{:ok, state}` - Initialization succeeded
  - `{:error, reason}` - Initialization failed
  """
  @callback init(opts :: keyword()) :: {:ok, state :: map()} | {:error, reason :: term()}

  @doc """
  Optional callback for custom termination logic.

  Called when agent is shutting down. Useful for cleanup operations
  like closing connections, saving state, etc.

  ## Arguments

  - `reason` - Termination reason
  - `state` - Current agent state

  ## Returns

  - `:ok` - Cleanup succeeded
  - `{:error, reason}` - Cleanup failed (termination continues anyway)
  """
  @callback terminate(reason :: term(), state :: map()) :: :ok | {:error, term()}

  @optional_callbacks init: 1, terminate: 2
end
