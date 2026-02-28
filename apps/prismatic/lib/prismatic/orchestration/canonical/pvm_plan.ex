defmodule Prismatic.Orchestration.Canonical.PVMPlan do
  @moduledoc """
  PVM (Program Verifiable Model) Plan for canonical orchestration.

  A PVM Plan represents the executable form of an IR Case, compiled with dependency
  resolution, parallel execution detection, and resource allocation.

  ## Structure

  - **plan_id** - Unique identifier (UUID)
  - **case_id** - Source IR Case identifier
  - **jobs** - List or graph of jobs to execute
  - **dependencies** - Job dependency information
  - **constraints** - Execution constraints (failure policy, timeouts)
  - **execution_strategy** - :sequential, :parallel, or :mixed

  ## Execution Strategies

  - **:sequential** - Execute jobs one at a time in order
  - **:parallel** - Execute independent jobs concurrently
  - **:mixed** - Combine sequential and parallel execution

  ## Example

      %PVMPlan{
        plan_id: "plan-123",
        case_id: "ir-case-456",
        jobs: [
          %{id: "job-1", type: :osint, agent: "email-specialist"},
          %{id: "job-2", type: :analysis, agent: "risk-commander", deps: ["job-1"]}
        ],
        dependencies: %{"job-2" => ["job-1"]},
        constraints: %{failure_policy: :halt_on_error, timeout_ms: 300_000},
        execution_strategy: :mixed
      }

  """

  @enforce_keys [:plan_id, :case_id, :jobs]
  defstruct [
    :plan_id,
    :case_id,
    :jobs,
    :dependencies,
    :constraints,
    :execution_strategy,
    :compiled_at
  ]

  alias Prismatic.Orchestration.Canonical.IRCase

  @type job :: map()
  @type dependencies :: %{String.t() => [String.t()]}
  @type constraints :: %{optional(atom()) => term()}
  @type execution_strategy :: :sequential | :parallel | :mixed

  @type t :: %__MODULE__{
          plan_id: String.t(),
          case_id: String.t(),
          jobs: [job()],
          dependencies: dependencies(),
          constraints: constraints(),
          execution_strategy: execution_strategy(),
          compiled_at: DateTime.t()
        }

  @doc """
  Compile IR Case to PVM Plan.

  Analyzes task dependencies, detects parallel execution opportunities,
  and builds executable plan.

  ## Parameters

  - `ir_case` - IR Case to compile

  ## Returns

  - `{:ok, plan}` - Success
  - `{:error, reason}` - Compilation error

  ## Examples

      iex> PVMPlan.from_ir_case(ir_case)
      {:ok, %PVMPlan{jobs: [...], execution_strategy: :mixed}}

  """
  @spec from_ir_case(IRCase.t()) :: {:ok, t()} | {:error, term()}
  def from_ir_case(%IRCase{} = ir_case) do
    plan_id = "plan-" <> Ecto.UUID.generate()

    # Convert tasks to jobs
    jobs = Enum.map(ir_case.tasks, &task_to_job/1)

    # Build dependency map
    dependencies = build_dependency_map(ir_case.tasks)

    # Determine execution strategy
    execution_strategy = determine_execution_strategy(jobs, dependencies)

    # Build constraints
    constraints = build_constraints(ir_case.invariants)

    plan = %__MODULE__{
      plan_id: plan_id,
      case_id: ir_case.case_id,
      jobs: jobs,
      dependencies: dependencies,
      constraints: constraints,
      execution_strategy: execution_strategy,
      compiled_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, plan}
  end

  @doc """
  Convert PVM Plan to Workflow format.

  Transforms plan into CrossDomain.Workflow structure for WorkflowEngine execution.

  ## Parameters

  - `plan` - PVM Plan to convert
  - `session_id` - Parent session identifier

  ## Returns

  - Workflow struct compatible with WorkflowEngine

  """
  @spec to_workflow(t(), String.t()) :: Prismatic.CrossDomain.Workflow.t()
  def to_workflow(%__MODULE__{} = plan, session_id) do
    %Prismatic.CrossDomain.Workflow{
      id: "workflow-#{plan.plan_id}",
      name: "PVM Plan Execution: #{plan.plan_id}",
      description: "Canonical orchestration workflow for case #{plan.case_id}",
      steps: Enum.map(plan.jobs, &job_to_step/1),
      context: %{
        plan_id: plan.plan_id,
        case_id: plan.case_id,
        session_id: session_id
      },
      status: :pending
    }
  end

  @doc """
  Convert PVM Plan to DAG execution plan.

  Transforms plan into format compatible with DAGExecutor.

  ## Returns

  - DAG execution plan map

  """
  @spec to_dag_plan(t()) :: map()
  def to_dag_plan(%__MODULE__{} = plan) do
    %{
      case_id: plan.case_id,
      nodes: Enum.map(plan.jobs, &job_to_node/1),
      edges: build_edges_from_dependencies(plan.dependencies)
    }
  end

  # === Private Implementation ===

  @spec task_to_job(map()) :: job()
  defp task_to_job(%{id: id, type: type, operation: operation, dependencies: dependencies}) do
    %{
      id: id,
      type: type,
      operation: operation,
      agent: operation_to_agent(operation),
      dependencies: dependencies,
      timeout_ms: 60_000,
      retry_policy: %{max_attempts: 3, backoff_ms: 1000}
    }
  end

  @spec build_dependency_map([map()]) :: dependencies()
  defp build_dependency_map(tasks) do
    tasks
    |> Enum.filter(fn task -> not Enum.empty?(task.dependencies) end)
    |> Map.new(fn task -> {task.id, task.dependencies} end)
  end

  @spec determine_execution_strategy([job()], dependencies()) :: execution_strategy()
  defp determine_execution_strategy(jobs, dependencies) do
    cond do
      # All jobs have dependencies → sequential
      Enum.all?(jobs, fn job -> Map.has_key?(dependencies, job.id) end) ->
        :sequential

      # No jobs have dependencies → parallel
      Enum.all?(jobs, fn job -> not Map.has_key?(dependencies, job.id) end) ->
        :parallel

      # Mix of sequential and parallel → mixed
      true ->
        :mixed
    end
  end

  @spec build_constraints(map()) :: constraints()
  defp build_constraints(invariants) when is_map(invariants) do
    %{
      failure_policy: Map.get(invariants, :failure_policy, :halt_on_error),
      timeout_ms: Map.get(invariants, :timeout_ms, 300_000),
      max_cost: Map.get(invariants, :max_cost, 1000),
      max_retries: 3
    }
  end

  defp build_constraints(_invariants) do
    %{
      failure_policy: :halt_on_error,
      timeout_ms: 300_000,
      max_cost: 1000,
      max_retries: 3
    }
  end

  @spec job_to_step(job()) :: Prismatic.CrossDomain.Workflow.Step.t()
  defp job_to_step(%{id: id, type: type, agent: agent, dependencies: dependencies}) do
    %Prismatic.CrossDomain.Workflow.Step{
      id: id,
      type: map_job_type_to_step_type(type),
      domain: map_job_type_to_domain(type),
      agent_requirements: [agent],
      data: %{job_id: id},
      dependencies: dependencies,
      status: :pending
    }
  end

  @spec job_to_node(job()) :: map()
  defp job_to_node(%{id: id, type: type, operation: operation}) do
    %{
      id: id,
      kind: type,
      op: operation,
      params: %{},
      outputs: []
    }
  end

  @spec build_edges_from_dependencies(dependencies()) :: [map()]
  defp build_edges_from_dependencies(dependencies) do
    Enum.flat_map(dependencies, fn {to_id, from_ids} ->
      Enum.map(from_ids, fn from_id ->
        %{
          from: from_id,
          to: to_id,
          type: :data_flow
        }
      end)
    end)
  end

  @spec map_job_type_to_step_type(atom()) :: atom()
  defp map_job_type_to_step_type(:osint), do: :agent
  defp map_job_type_to_step_type(:analysis), do: :agent
  defp map_job_type_to_step_type(:storage), do: :storage
  defp map_job_type_to_step_type(_type), do: :agent

  @spec map_job_type_to_domain(atom()) :: atom()
  defp map_job_type_to_domain(:osint), do: :intelligence
  defp map_job_type_to_domain(:analysis), do: :intelligence
  defp map_job_type_to_domain(:storage), do: :persistence
  defp map_job_type_to_domain(_type), do: :intelligence

  @spec operation_to_agent(atom()) :: String.t()
  defp operation_to_agent(:email_breach_check), do: "email-intelligence-specialist"
  defp operation_to_agent(:business_registry_lookup), do: "czech-business-intelligence-specialist"
  defp operation_to_agent(:risk_assessment), do: "risk-intelligence-commander"
  defp operation_to_agent(:compliance_check), do: "compliance-specialist"
  defp operation_to_agent(_operation), do: "osint-engines-specialist"
end
