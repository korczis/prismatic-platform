defmodule Prismatic.Agents.Traits.Coordination do
  @moduledoc """
  Protocol for agents with coordination capabilities.

  Agents implementing this trait can coordinate multi-agent workflows,
  delegate tasks, manage dependencies, and aggregate results.

  ## Capabilities

  - Task delegation and distribution
  - Workflow orchestration
  - Result aggregation
  - Dependency management
  - Conflict resolution

  ## Usage

      defmodule MyApp.Agents.Coordinator do
        use Prismatic.Agents.Agent

        defimpl Prismatic.Agents.Traits.Coordination do
          @spec delegate_task(term(), term(), term(), term()) :: term()
          def delegate_task(agent_state, task, target_agents, options) do
            # Distribute task to agents
            results = distribute_and_wait(target_agents, task)
            {:ok, aggregate_results(results)}
          end

          @spec capabilities(term()) :: term()
          def capabilities(agent_state) do
            [:task_delegation, :workflow_orchestration, :result_aggregation]
          end
        end
      end

  """

  @type task :: map()
  @type agent_id :: String.t()
  @type coordination_options :: keyword()
  @type coordination_result :: map()

  @doc """
  Delegates a task to specified agents and coordinates execution.

  ## Arguments

  - `agent_state` - Current coordinator state
  - `task` - Task to delegate
  - `target_agents` - List of agent IDs to delegate to
  - `options` - Coordination options:
    - `:strategy` - Delegation strategy (:parallel, :sequential, :round_robin)
    - `:timeout` - Max wait time for completion (ms)
    - `:aggregation` - Result aggregation method (:merge, :vote, :first)

  ## Returns

  - `{:ok, coordination_result}` - Task completed successfully
  - `{:error, reason}` - Coordination failed

  """
  @callback delegate_task(
              agent_state :: map(),
              task :: task(),
              target_agents :: [agent_id()],
              options :: coordination_options()
            ) ::
              {:ok, coordination_result()} | {:error, term()}

  @doc """
  Orchestrates a multi-step workflow across multiple agents.

  ## Arguments

  - `agent_state` - Current coordinator state
  - `workflow` - Workflow definition with steps and dependencies
  - `options` - Orchestration options

  ## Returns

  - `{:ok, workflow_result}` - Workflow completed
  - `{:error, reason}` - Workflow failed

  """
  @callback orchestrate_workflow(
              agent_state :: map(),
              workflow :: map(),
              options :: coordination_options()
            ) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Aggregates results from multiple agents.

  ## Arguments

  - `agent_state` - Current coordinator state
  - `results` - List of results from agents
  - `options` - Aggregation options

  ## Returns

  - `{:ok, aggregated_result}` - Aggregation completed
  - `{:error, reason}` - Aggregation failed

  """
  @callback aggregate_results(
              agent_state :: map(),
              results :: [term()],
              options :: coordination_options()
            ) ::
              {:ok, term()} | {:error, term()}

  @doc """
  Returns list of coordination capabilities this agent provides.

  ## Returns

  List of capability atoms like:
  - `:task_delegation`
  - `:workflow_orchestration`
  - `:result_aggregation`
  - `:dependency_management`
  - `:conflict_resolution`

  """
  @callback capabilities(agent_state :: map()) :: [atom()]
end
