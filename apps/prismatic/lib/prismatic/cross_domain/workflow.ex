# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.CrossDomain.Workflow do
  @moduledoc """
  Unified workflow specification for cross-domain operations.

  Workflows define multi-step operations that span across Storage, Web, and Agent domains
  with dependency management and parallel execution support.

  ## Features

  - **Dependency Management**: Steps can depend on completion of other steps
  - **Parallel Execution**: Independent steps execute concurrently
  - **Status Tracking**: Real-time workflow and step status monitoring
  - **Context Passing**: Results from previous steps available to dependent steps
  - **Error Handling**: Graceful failure handling with retry and rollback support

  ## Workflow Lifecycle

  1. `:pending` - Workflow created, not yet started
  2. `:running` - Execution in progress
  3. `:completed` - All steps completed successfully
  4. `:failed` - Execution failed (critical step failed)
  5. `:cancelled` - Manually cancelled

  ## Usage

      alias Prismatic.CrossDomain.{Workflow, Step}

      workflow = %Workflow{
        id: "workflow-123",
        name: "osint-investigation",
        description: "Complete OSINT investigation workflow",
        steps: [
          %Step{
            id: "data-collection",
            type: :agent,
            domain: :osint,
            agent_requirements: ["osint-dns-specialist"],
            data: %{domain: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
            dependencies: [],
            status: :pending
          },
          %Step{
            id: "storage-persist",
            type: :storage,
            domain: :persistence,
            data: %{adapter: :postgresql},
            dependencies: ["data-collection"],
            status: :pending
          }
        ],
        context: %{user_id: "user-123"},
        status: :pending
      }

      {:ok, workflow_id} = CrossDomain.WorkflowEngine.start_workflow(workflow)

  """

  alias Prismatic.CrossDomain.Workflow.Step

  @enforce_keys [:id, :name, :steps]
  defstruct [
    :id,
    :name,
    :description,
    :steps,
    :context,
    :status,
    :started_at,
    :completed_at,
    :error,
    metadata: %{}
  ]

  @type status :: :pending | :running | :completed | :failed | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          steps: [Step.t()],
          context: map(),
          status: status(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          error: term() | nil,
          metadata: map()
        }

  @doc """
  Creates a new workflow with the given attributes.

  ## Parameters

  - `attrs` - Workflow attributes including `:id`, `:name`, `:steps`

  ## Examples

      iex> Workflow.new(%{
      ...>   id: "wf-1",
      ...>   name: "test-workflow",
      ...>   steps: []
      ...> })
      {:ok, %Workflow{id: "wf-1", name: "test-workflow", status: :pending}}

  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) do
    workflow = %__MODULE__{
      id: Map.fetch!(attrs, :id),
      name: Map.fetch!(attrs, :name),
      description: Map.get(attrs, :description),
      steps: Map.get(attrs, :steps, []),
      context: Map.get(attrs, :context, %{}),
      status: :pending,
      metadata: Map.get(attrs, :metadata, %{})
    }

    {:ok, workflow}
  rescue
    KeyError -> {:error, :missing_required_fields}
  end

  @doc """
  Validates a workflow definition.

  Checks for:
  - Required fields present
  - Valid step definitions
  - No circular dependencies
  - All dependencies reference valid steps

  ## Examples

      iex> Workflow.validate(workflow)
      :ok

      iex> Workflow.validate(invalid_workflow)
      {:error, ["circular dependency detected", "invalid step: missing-step"]}

  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = workflow) do
    errors =
      []
      |> validate_steps(workflow.steps)
      |> validate_dependencies(workflow.steps)
      |> validate_no_circular_deps(workflow.steps)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_steps(errors, steps) do
    Enum.reduce(steps, errors, fn step, acc ->
      case Step.validate(step) do
        :ok -> acc
        {:error, step_errors} -> ["step #{step.id}: #{inspect(step_errors)}" | acc]
      end
    end)
  end

  defp validate_dependencies(errors, steps) do
    step_ids = MapSet.new(steps, & &1.id)

    Enum.reduce(steps, errors, fn step, acc ->
      invalid_deps =
        Enum.reject(step.dependencies, &MapSet.member?(step_ids, &1))

      case invalid_deps do
        [] -> acc
        deps -> ["step #{step.id} has invalid dependencies: #{inspect(deps)}" | acc]
      end
    end)
  end

  defp validate_no_circular_deps(errors, steps) do
    case detect_circular_dependencies(steps) do
      [] -> errors
      cycles -> ["circular dependencies detected: #{inspect(cycles)}" | errors]
    end
  end

  defp detect_circular_dependencies(steps) do
    # Build dependency graph
    graph =
      steps
      |> Enum.map(fn step -> {step.id, step.dependencies} end)
      |> Enum.into(%{})

    # Check each step for cycles
    steps
    |> Enum.filter(fn step ->
      has_cycle?(step.id, graph, MapSet.new())
    end)
    |> Enum.map(& &1.id)
  end

  defp has_cycle?(step_id, graph, visited) do
    if MapSet.member?(visited, step_id) do
      true
    else
      new_visited = MapSet.put(visited, step_id)
      dependencies = Map.get(graph, step_id, [])

      Enum.any?(dependencies, fn dep ->
        has_cycle?(dep, graph, new_visited)
      end)
    end
  end

  @doc """
  Gets all steps that are ready to execute (dependencies met).

  ## Parameters

  - `workflow` - The workflow
  - `completed_steps` - MapSet of completed step IDs

  ## Examples

      iex> Workflow.get_ready_steps(workflow, MapSet.new(["step-1"]))
      [%Step{id: "step-2", dependencies: ["step-1"]}]

  """
  @spec get_ready_steps(t(), MapSet.t()) :: [Step.t()]
  def get_ready_steps(%__MODULE__{steps: steps}, completed_steps) do
    Enum.filter(steps, fn step ->
      step.status == :pending and
        Enum.all?(step.dependencies, &MapSet.member?(completed_steps, &1))
    end)
  end

  @doc """
  Updates a step's status within the workflow.

  ## Parameters

  - `workflow` - The workflow
  - `step_id` - ID of the step to update
  - `status` - New status (:running, :completed, :failed)

  ## Examples

      iex> Workflow.update_step_status(workflow, "step-1", :completed)
      %Workflow{steps: [%Step{id: "step-1", status: :completed}]}

  """
  @spec update_step_status(t(), String.t(), Step.status()) :: t()
  def update_step_status(%__MODULE__{steps: steps} = workflow, step_id, status) do
    updated_steps =
      Enum.map(steps, fn step ->
        if step.id == step_id do
          %{step | status: status}
        else
          step
        end
      end)

    %{workflow | steps: updated_steps}
  end

  @doc """
  Calculates workflow completion percentage.

  ## Examples

      iex> Workflow.completion_percentage(workflow)
      75.0

  """
  @spec completion_percentage(t()) :: float()
  def completion_percentage(%__MODULE__{steps: steps}) do
    total = length(steps)

    if total == 0 do
      100.0
    else
      completed =
        Enum.count(steps, fn step ->
          step.status in [:completed, :failed, :cancelled]
        end)

      completed / total * 100.0
    end
  end
end
