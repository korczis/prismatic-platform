defmodule PrismaticAgents.Coordination.AgentBehaviour do
  @moduledoc """
  Behaviour defining the contract for all Prismatic agents.

  All agents in the Prismatic Platform must implement this behaviour to ensure
  consistent coordination, discovery, and execution patterns.

  ## Required Callbacks

  - `capabilities/0` - Returns list of agent capabilities
  - `execute/2` - Executes a task with given context

  ## Usage

      defmodule MyAgent do
        @behaviour PrismaticAgents.Coordination.AgentBehaviour

        @impl true
        @spec capabilities() :: term()
        def capabilities do
          [:data_processing, :analysis, :reporting]
        end

        @impl true
        @spec execute(term(), term()) :: term()
        def execute(task, context) do
          # Implementation
          {:ok, result}
        end
      end
  """

  @type capability :: atom()
  @type task :: %{
          type: atom(),
          params: map(),
          priority: :critical | :high | :normal | :low,
          timeout: pos_integer() | :infinity
        }
  @type context :: map()
  @type execution_result :: {:ok, term()} | {:error, term()}

  @doc """
  Returns a list of capabilities this agent provides.

  Capabilities are atoms representing what the agent can do.
  Used for agent discovery and task routing.

  ## Examples

      iex> MyAgent.capabilities()
      [:code_review, :security_audit, :performance_analysis]
  """
  @callback capabilities() :: [capability()]

  @doc """
  Execute a task with the given context.

  ## Parameters

    * `task` - Task map containing:
      * `:type` - Type of task to execute
      * `:params` - Task-specific parameters
      * `:priority` - Task priority level
      * `:timeout` - Maximum execution time
    * `context` - Execution context with additional data

  ## Returns

    * `{:ok, result}` - Successful execution with result
    * `{:error, reason}` - Execution failure with reason

  ## Examples

      # Example task execution call
      task = %{type: :analyze, params: %{file: "foo.ex"}, priority: :normal, timeout: 5000}
      MyAgent.execute(task, %{user_id: "123"})
      # => {:ok, %{analysis: []}}

  """
  @callback execute(task(), context()) :: execution_result()
end
