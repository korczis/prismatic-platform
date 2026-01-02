defmodule PrismaticCore.Behaviour.Agent do
  @moduledoc """
  Shared agent behavior for all Prismatic Platform agents.

  This behavior defines the common interface that all agents must implement,
  providing consistency across different agent types (OSINT specialists,
  coordinators, analysts, etc.).

  ## Required Callbacks

  ### Core Operations
  - `start_link/1` - Start the agent process
  - `handle_task/2` - Execute a task
  - `get_capabilities/1` - List agent capabilities

  ### Health & Status
  - `health_check/1` - Check agent health
  - `get_status/1` - Get current agent status

  ## Optional Callbacks

  Agents may implement additional callbacks for advanced functionality:
  - `coordinate/3` - Coordinate with other agents
  - `delegate/3` - Delegate tasks to other agents

  ## Usage

      defmodule MyAgent do
        use GenServer
        @behaviour PrismaticCore.Behaviour.Agent

        @impl true
        @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
        def start_link(opts) do
          GenServer.start_link(__MODULE__, opts, name: __MODULE__)
        end

        @impl true
        @spec handle_task(term(), term()) :: term()
        def handle_task(agent, task) do
          # Implementation
        end

        # ... other required callbacks
      end

  ## Task Format

  Tasks should follow this standardized format:

      %{
        id: "task-uuid",
        type: "task_type",
        input: %{}, # task-specific input
        priority: :normal | :high | :critical,
        timeout: 30_000, # milliseconds
        metadata: %{}
      }

  ## Response Format

  Task responses should follow this standardized format:

      %{
        task_id: "task-uuid",
        status: :completed | :failed | :partial,
        output: %{}, # task-specific output
        duration_ms: 1250,
        metadata: %{}
      }

  """

  @type agent :: GenServer.server()
  @type task :: map()
  @type task_response :: map()
  @type capability :: String.t()
  @type agent_status :: :idle | :busy | :error | :stopped
  @type reason :: atom() | String.t()
  @type coordination_result :: term()

  # Core Operations

  @doc """
  Starts the agent process.

  ## Parameters

    - `opts` - Agent options and configuration

  ## Returns

    - `{:ok, pid}` on success
    - `{:error, reason}` on failure

  ## Examples

      {:ok, pid} = MyAgent.start_link(name: "agent-001", capabilities: ["analysis"])

  """
  @callback start_link(keyword()) :: GenServer.on_start()

  @doc """
  Handles a task execution request.

  ## Parameters

    - `agent` - Agent process reference
    - `task` - Task to execute

  ## Returns

    - `{:ok, response}` on successful completion
    - `{:error, reason}` on failure
    - `{:partial, response}` for partial completion

  ## Examples

      task = %{
        id: "task-123",
        type: "data_analysis",
        input: %{dataset: "users.csv", analysis_type: "summary"}
      }

      {:ok, response} = MyAgent.handle_task(agent, task)

  """
  @callback handle_task(agent(), task()) :: {:ok, task_response()} | {:error, reason()} | {:partial, task_response()}

  @doc """
  Gets the list of capabilities supported by the agent.

  ## Parameters

    - `agent` - Agent process reference

  ## Returns

    - `{:ok, capabilities}` where capabilities is a list of strings

  ## Examples

      {:ok, ["data_analysis", "visualization"]} = MyAgent.get_capabilities(agent)

  """
  @callback get_capabilities(agent()) :: {:ok, [capability()]}

  @doc """
  Performs a health check on the agent.

  ## Parameters

    - `agent` - Agent process reference

  ## Returns

    - `:ok` if agent is healthy
    - `{:ok, details}` if agent is healthy with additional info
    - `{:error, reason}` if agent is unhealthy

  ## Examples

      :ok = MyAgent.health_check(agent)
      {:ok, %{memory_usage: 1024, active_tasks: 2}} = MyAgent.health_check(agent)

  """
  @callback health_check(agent()) :: :ok | {:ok, map()} | {:error, reason()}

  @doc """
  Gets the current status of the agent.

  ## Parameters

    - `agent` - Agent process reference

  ## Returns

    - `{:ok, status}` where status is an atom
    - `{:error, reason}` on failure

  ## Examples

      {:ok, :idle} = MyAgent.get_status(agent)
      {:ok, :busy} = MyAgent.get_status(agent)

  """
  @callback get_status(agent()) :: {:ok, agent_status()} | {:error, reason()}

  # Optional Callbacks

  @doc """
  Coordinates with other agents to accomplish a task.

  This is an optional callback for agents that support coordination.

  ## Parameters

    - `agent` - Agent process reference
    - `other_agents` - List of other agent references
    - `coordination_task` - Task requiring coordination

  ## Returns

    - `{:ok, result}` on successful coordination
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if coordination is not supported

  """
  @callback coordinate(agent(), [agent()], task()) :: {:ok, coordination_result()} | {:error, reason()}

  @doc """
  Delegates a task to another agent.

  This is an optional callback for agents that support delegation.

  ## Parameters

    - `agent` - Agent process reference (delegator)
    - `target_agent` - Target agent to delegate to
    - `delegated_task` - Task to delegate

  ## Returns

    - `{:ok, response}` on successful delegation
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if delegation is not supported

  """
  @callback delegate(agent(), agent(), task()) :: {:ok, task_response()} | {:error, reason()}

  # Default implementations for optional callbacks

  @optional_callbacks [
    coordinate: 3,
    delegate: 3
  ]

  @doc """
  Provides default implementations for optional callbacks.

  Include this in your agent module to get default implementations:

      defmodule MyAgent do
        use GenServer
        @behaviour PrismaticCore.Behaviour.Agent
        use PrismaticCore.Behaviour.Agent

        # Required callbacks...
      end

  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticCore.Behaviour.Agent

      # Default implementations for optional callbacks
      def coordinate(_agent, _other_agents, _task), do: {:error, :not_supported}
      def delegate(_agent, _target_agent, _task), do: {:error, :not_supported}

      # Allow overriding
      defoverridable coordinate: 3, delegate: 3
    end
  end

  @doc """
  Utility function to validate task format.

  ## Parameters

    - `task` - Task to validate

  ## Returns

    - `:ok` if task is valid
    - `{:error, reason}` if task is invalid

  """
  @spec validate_task(task()) :: :ok | {:error, reason()}
  def validate_task(%{id: id, type: type} = task) when is_binary(id) and is_binary(type) do
    cond do
      id == "" -> {:error, :empty_task_id}
      type == "" -> {:error, :empty_task_type}
      not is_map(Map.get(task, :input, %{})) -> {:error, :invalid_input_format}
      true -> :ok
    end
  end

  def validate_task(_task), do: {:error, :invalid_task_format}

  @doc """
  Utility function to build a standardized task response.

  ## Parameters

    - `task_id` - ID of the completed task
    - `status` - Task completion status
    - `output` - Task output data
    - `duration_ms` - Task duration in milliseconds
    - `metadata` - Additional metadata

  ## Returns

    - Standardized task response map

  """
  @spec build_response(String.t(), atom(), map(), integer(), map()) :: task_response()
  @doc """
  Builds response given task id and given status and given output and given duration ms.

    iex> PrismaticCore.Behaviour.Agent.build_response("id_1", arg_1, arg_1, arg_1, arg_1)
    %{...}

    iex> PrismaticCore.Behaviour.Agent.build_response("id_2", arg_2, arg_2, arg_2, arg_2)
    %{...}

    iex> PrismaticCore.Behaviour.Agent.build_response("id_3", arg_3, arg_3, arg_3, arg_3)
    %{...}
  """
  def build_response(task_id, status, output, duration_ms, metadata \\ %{}) do
    %{
      task_id: task_id,
      status: status,
      output: output,
      duration_ms: duration_ms,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Utility function to measure task execution time and emit telemetry.

  ## Parameters

    - `fun` - Function to execute
    - `agent_type` - Type of agent
    - `task_type` - Type of task

  ## Returns

    - `{result, duration_ms}`

  """
  @spec time_task(function(), String.t(), String.t()) :: {term(), integer()}
  @doc """
  Executes time task.

    iex> PrismaticCore.Behaviour.Agent.time_task(fn x -> x end, arg_1, arg_1)
    result

    iex> PrismaticCore.Behaviour.Agent.time_task(fn x -> x end, arg_2, arg_2)
    result

    iex> PrismaticCore.Behaviour.Agent.time_task(fn x -> x end, arg_3, arg_3)
    result
  """
  def time_task(fun, agent_type, task_type) when is_function(fun, 0) do
    {result, measurements} = PrismaticCore.Utils.Telemetry.span(
      [:prismatic, :core, :agent, :task],
      %{agent_type: agent_type, task_type: task_type},
      fun
    )

    duration_ms = div(measurements.duration, 1000)
    {result, duration_ms}
  end

  @doc """
  Utility function to register an agent in the platform registry.

  ## Parameters

    - `name` - Agent name
    - `type` - Agent type
    - `pid` - Agent process ID
    - `capabilities` - List of agent capabilities

  ## Returns

    - `:ok` on successful registration
    - `{:error, reason}` on failure

  """
  @spec register_agent(String.t(), String.t(), pid(), [capability()]) :: :ok | {:error, reason()}
  @doc """
  Executes register agent.

    iex> PrismaticCore.Behaviour.Agent.register_agent("name_1", arg_1, "id_1", arg_1)
    result

    iex> PrismaticCore.Behaviour.Agent.register_agent("name_2", arg_2, "id_2", arg_2)
    result

    iex> PrismaticCore.Behaviour.Agent.register_agent("name_3", arg_3, "id_3", arg_3)
    result
  """
  def register_agent(name, type, pid, capabilities) when is_pid(pid) and is_list(capabilities) do
    case Registry.register(PrismaticCore.Registry, {:agent, name}, %{
      type: type,
      capabilities: capabilities,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }) do
      {:ok, _} ->
        PrismaticCore.Utils.Logging.info("Agent registered", %{
          name: name,
          type: type,
          capabilities: capabilities
        })
        :ok

      {:error, {:already_registered, _pid}} ->
        {:error, :already_registered}
    end
  end

  @doc """
  Utility function to unregister an agent from the platform registry.

  ## Parameters

    - `name` - Agent name

  ## Returns

    - `:ok` always

  """
  @spec unregister_agent(String.t()) :: :ok
  @doc """
  Executes unregister agent.

    iex> PrismaticCore.Behaviour.Agent.unregister_agent("name_1")
    result

    iex> PrismaticCore.Behaviour.Agent.unregister_agent("name_2")
    result

    iex> PrismaticCore.Behaviour.Agent.unregister_agent("name_3")
    result
  """
  def unregister_agent(name) do
    Registry.unregister(PrismaticCore.Registry, {:agent, name})

    PrismaticCore.Utils.Logging.info("Agent unregistered", %{
      name: name
    })

    :ok
  end

  @doc """
  Utility function to find agents by capability.

  ## Parameters

    - `capability` - Required capability

  ## Returns

    - List of agent pids that have the capability

  """
  @spec find_agents_by_capability(capability()) :: [pid()]
  @doc """
  Finds agents by capability given capability.

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_capability(arg_1)
    {:ok, result}

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_capability(arg_2)
    {:ok, result}

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_capability(arg_3)
    {:ok, result}
  """
  def find_agents_by_capability(capability) when is_binary(capability) do
    Registry.select(PrismaticCore.Registry, [
      {
        {{:agent, :"$1"}, :"$2", %{capabilities: :"$3"}},
        [{:in, {:const, capability}, :"$3"}],
        [:"$2"]
      }
    ])
  end

  @doc """
  Utility function to find agents by type.

  ## Parameters

    - `type` - Agent type

  ## Returns

    - List of agent pids of the specified type

  """
  @spec find_agents_by_type(String.t()) :: [pid()]
  @doc """
  Finds agents by type given type.

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_type(arg_1)
    {:ok, result}

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_type(arg_2)
    {:ok, result}

    iex> PrismaticCore.Behaviour.Agent.find_agents_by_type(arg_3)
    {:ok, result}
  """
  def find_agents_by_type(type) when is_binary(type) do
    Registry.select(PrismaticCore.Registry, [
      {
        {{:agent, :"$1"}, :"$2", %{type: :"$3"}},
        [{:==, :"$3", {:const, type}}],
        [:"$2"]
      }
    ])
  end

  @doc """
  Utility function to get all registered agents.

  ## Returns

    - List of {name, pid, metadata} tuples

  """
  @spec list_agents() :: [{String.t(), pid(), map()}]
  def list_agents do
    Registry.select(PrismaticCore.Registry, [
      {
        {{:agent, :"$1"}, :"$2", :"$3"},
        [],
        [{{:"$1", :"$2", :"$3"}}]
      }
    ])
  end

  @doc """
  Utility function to check if an agent supports a capability.

  ## Parameters

    - `agent` - Agent process reference
    - `capability` - Capability to check

  ## Returns

    - `true` if agent supports the capability, `false` otherwise

  """
  @spec supports_capability?(agent(), capability()) :: boolean()
  def supports_capability?(agent, capability) when is_binary(capability) do
    case get_capabilities(agent) do
      {:ok, capabilities} -> capability in capabilities
      _ -> false
    end
  end

  # Private helper to call get_capabilities
  defp get_capabilities(agent) do
    try do
      apply(agent.__struct__, :get_capabilities, [agent])
    rescue
      _ -> {:error, :not_available}
    end
  end
end
