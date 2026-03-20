# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Investigation do
  @moduledoc """
  Multi-agent investigation orchestration system.

  Coordinates hundreds of specialized agents working together on complex
  investigations in real-time, creating collective intelligence through
  parallel execution, cross-domain synthesis, and hierarchical command.

  ## Architecture

  The investigation system is built around four core components:

  - `Investigation.Orchestrator` - Central GenServer managing investigation lifecycle
  - `Investigation.Planner` - Decomposes targets into parallelizable agent tasks
  - `Investigation.Aggregator` - Correlates and synthesizes multi-agent results
  - `Investigation.Escalation` - Automatic escalation for complex findings

  ## Investigation Lifecycle

  1. **Planning** - Target decomposition into agent tasks with dependency graph
  2. **Dispatch** - Parallel task distribution to optimal agents via capability matching
  3. **Execution** - Monitored agent execution with timeout and retry handling
  4. **Aggregation** - Cross-domain result correlation and synthesis
  5. **Escalation** - Automatic escalation for high-severity or cross-domain findings
  6. **Reporting** - Structured investigation report generation

  ## Usage

      # Start a new investigation
      {:ok, inv_id} = Investigation.start(%{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :comprehensive,
        priority: :high,
        domains: [:osint, :security, :financial, :legal]
      })

      # Monitor progress
      {:ok, status} = Investigation.status(inv_id)

      # Get results when complete
      {:ok, report} = Investigation.report(inv_id)

      # Cancel investigation
      :ok = Investigation.cancel(inv_id)

  ## Coordination Strategies

  - **Fan-Out**: Dispatch same target to multiple domain specialists in parallel
  - **Pipeline**: Sequential enrichment where each agent adds to the intelligence
  - **Competitive**: Race multiple agents for time-critical findings
  - **Consensus**: Require agreement from multiple analysts on high-stakes findings
  - **Hierarchical**: Commander agents coordinate specialist agent squads

  ## Performance Characteristics

  - Sub-second task routing to optimal agents
  - Parallel execution across 50+ agents simultaneously
  - Real-time result streaming via PubSub
  - Automatic load balancing and failover
  - Investigation-level timeout and resource management
  """

  alias PrismaticAgents.Investigation.{Orchestrator, Planner}

  @type investigation_id :: String.t()
  @type investigation_type :: :quick | :standard | :comprehensive | :deep | :targeted
  @type investigation_priority :: :low | :normal | :high | :critical
  @type investigation_domain :: :osint | :security | :financial | :legal | :technical |
                                :compliance | :reputation | :infrastructure | :social | :cyber

  @type investigation_spec :: %{
          required(:target) => String.t(),
          optional(:type) => investigation_type(),
          optional(:priority) => investigation_priority(),
          optional(:domains) => [investigation_domain()],
          optional(:timeout_ms) => pos_integer(),
          optional(:max_agents) => pos_integer(),
          optional(:metadata) => map()
        }

  @type investigation_status :: :planning | :dispatching | :executing | :aggregating |
                                :escalating | :complete | :failed | :cancelled

  @doc """
  Starts a new investigation with the given specification.

  Returns `{:ok, investigation_id}` on success.

  ## Parameters

  - `spec` - Investigation specification map:
    - `:target` (required) - Investigation target (domain, entity, etc.)
    - `:type` - Investigation depth (:quick, :standard, :comprehensive, :deep, :targeted)
    - `:priority` - Priority level (:low, :normal, :high, :critical)
    - `:domains` - List of investigation domains to cover
    - `:timeout_ms` - Overall investigation timeout (default: 10 minutes)
    - `:max_agents` - Maximum concurrent agents (default: 50)
    - `:metadata` - Additional context for the investigation

  ## Examples

      {:ok, inv_id} = Investigation.start(%{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :comprehensive,
        priority: :high,
        domains: [:osint, :security, :financial]
      })

  """
  @spec start(investigation_spec()) :: {:ok, investigation_id()} | {:error, term()}
  def start(spec) do
    with :ok <- validate_spec(spec) do
      Orchestrator.start_investigation(spec)
    end
  end

  @doc """
  Gets the current status of an investigation.

  ## Examples

      {:ok, status} = Investigation.status(inv_id)
      # => %{
      #   id: "inv-abc123",
      #   status: :executing,
      #   progress: 0.65,
      #   agents_active: 12,
      #   tasks_complete: 28,
      #   tasks_total: 43,
      #   findings_count: 7,
      #   elapsed_ms: 15234
      # }

  """
  @spec status(investigation_id()) :: {:ok, map()} | {:error, :not_found}
  def status(investigation_id) do
    Orchestrator.get_investigation_status(investigation_id)
  end

  @doc """
  Gets the final report for a completed investigation.

  Returns aggregated findings, risk assessment, and recommendations.

  ## Examples

      {:ok, report} = Investigation.report(inv_id)

  """
  @spec report(investigation_id()) :: {:ok, map()} | {:error, term()}
  def report(investigation_id) do
    Orchestrator.get_investigation_report(investigation_id)
  end

  @doc """
  Cancels a running investigation.

  Terminates all active agent tasks and marks the investigation as cancelled.

  ## Examples

      :ok = Investigation.cancel(inv_id)

  """
  @spec cancel(investigation_id()) :: :ok | {:error, term()}
  def cancel(investigation_id) do
    Orchestrator.cancel_investigation(investigation_id)
  end

  @doc """
  Lists all investigations, optionally filtered by status.

  ## Examples

      {:ok, investigations} = Investigation.list()
      {:ok, active} = Investigation.list(status: :executing)

  """
  @spec list(keyword()) :: {:ok, [map()]}
  def list(opts \\ []) do
    Orchestrator.list_investigations(opts)
  end

  @doc """
  Plans an investigation without executing it.

  Useful for previewing agent assignments and task decomposition.

  ## Examples

      {:ok, plan} = Investigation.plan(%{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :comprehensive,
        domains: [:osint, :security]
      })

  """
  @spec plan(investigation_spec()) :: {:ok, map()} | {:error, term()}
  def plan(spec) do
    with :ok <- validate_spec(spec) do
      Planner.create_plan(spec)
    end
  end

  @doc """
  Gets metrics for the investigation system.

  ## Examples

      {:ok, metrics} = Investigation.metrics()

  """
  @spec metrics() :: {:ok, map()}
  def metrics do
    Orchestrator.get_metrics()
  end

  # Private functions

  @spec validate_spec(investigation_spec()) :: :ok | {:error, term()}
  defp validate_spec(spec) do
    cond do
      not is_map(spec) ->
        {:error, {:invalid_spec, "spec must be a map"}}

      not Map.has_key?(spec, :target) ->
        {:error, {:missing_field, :target}}

      not is_binary(Map.get(spec, :target)) ->
        {:error, {:invalid_field, :target, "must be a string"}}

      Map.get(spec, :target) == "" ->
        {:error, {:invalid_field, :target, "must not be empty"}}

      Map.has_key?(spec, :type) and
          Map.get(spec, :type) not in [:quick, :standard, :comprehensive, :deep, :targeted] ->
        {:error, {:invalid_field, :type, "must be one of: quick, standard, comprehensive, deep, targeted"}}

      Map.has_key?(spec, :priority) and
          Map.get(spec, :priority) not in [:low, :normal, :high, :critical] ->
        {:error, {:invalid_field, :priority, "must be one of: low, normal, high, critical"}}

      true ->
        :ok
    end
  end
end
