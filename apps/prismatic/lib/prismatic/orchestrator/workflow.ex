defmodule Prismatic.Orchestrator.Workflow do
  @moduledoc """
  Dynamic workflow definition with YAML/JSON support and runtime agent selection.

  Represents a declarative workflow definition that can be loaded from external files
  and executed with dynamic agent selection based on patterns and capabilities.

  ## Core Concepts

  **Workflow**: Collection of steps with dependencies and metadata
  **Step**: Individual unit of work with dynamic agent selection
  **Dependencies**: DAG-based execution order
  **Agent Selection**: Runtime agent selection based on capabilities/patterns

  ## Structure

      %Workflow{
        id: "workflow-abc123",
        name: "osint_investigation",
        description: "Multi-agent OSINT investigation workflow",
        steps: [%Step{...}, ...],
        dependencies: %{"step2" => ["step1"], ...},
        status: :pending,
        metadata: %{created_by: "alpha_squad", version: "1.0.0"},
        created_at: ~U[2025-11-27 10:00:00Z],
        updated_at: ~U[2025-11-27 10:00:00Z],
        version: "1.0.0",
        tags: ["osint", "investigation"],
        execution_context: %{session_id: "sess-123", priority: :high}
      }

  ## Usage

      # Create workflow from definition
      workflow = Workflow.new(definition, metadata)

      # Validate workflow structure
      :ok = Workflow.validate(workflow)

      # Update workflow status
      {:ok, workflow} = Workflow.update_status(workflow, :running)

      # Get execution order based on dependencies
      execution_order = Workflow.execution_order(workflow)

  ## Integration

  - Integrates with `Orchestrator.dispatch/1` for execution
  - Uses `EventStreamingAdapter` for workflow events
  - Leverages `StepRunner` for step execution
  - Supports dynamic agent selection via `AgentSelector`
  """

  @enforce_keys [:id, :name, :steps, :status, :created_at]
  defstruct [
    :id,
    :name,
    :description,
    :steps,
    :dependencies,
    :status,
    :metadata,
    :created_at,
    :updated_at,
    :version,
    :tags,
    :execution_context
  ]

  @type workflow_status ::
          :pending | :validating | :ready | :running | :paused | :completed | :failed | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          steps: [Prismatic.Orchestrator.WorkflowStep.t()],
          dependencies: %{String.t() => [String.t()]},
          status: workflow_status(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          version: String.t(),
          tags: [String.t()],
          execution_context: map()
        }

  alias Prismatic.Orchestrator.{WorkflowStep, DeterministicUUID}

  @doc """
  Create new workflow from definition map.

  ## Parameters

  - `definition` - Workflow definition map with required keys:
    - `:name` - Workflow name (string)
    - `:steps` - List of step definitions (maps)
    - `:dependencies` - Optional dependency map
    - `:description` - Optional description
    - `:tags` - Optional tags list
  - `metadata` - Additional workflow metadata
  - `execution_context` - Execution context (session_id, priority, etc.)

  ## Returns

  Workflow struct with generated UUID and validated structure.

  ## Examples

      iex> definition = %{
      ...>   name: "osint_investigation",
      ...>   description: "Multi-agent OSINT workflow",
      ...>   steps: [
      ...>     %{id: "step1", name: "email_analysis", agent_pattern: "email-*"},
      ...>     %{id: "step2", name: "domain_analysis", agent_pattern: "domain-*"}
      ...>   ],
      ...>   dependencies: %{"step2" => ["step1"]},
      ...>   tags: ["osint", "investigation"]
      ...> }
      iex> metadata = %{created_by: "alpha_squad", version: "1.0.0"}
      iex> execution_context = %{session_id: "sess-123", priority: :high}
      iex> workflow = Workflow.new(definition, metadata, execution_context)
      iex> workflow.name
      "osint_investigation"
      iex> length(workflow.steps)
      2
      iex> workflow.status
      :pending
      iex> is_binary(workflow.id)
      true
  """
  @spec new(map(), map(), map()) :: t()
  def new(definition, metadata \\ %{}, execution_context \\ %{})
      when is_map(definition) and is_map(metadata) and is_map(execution_context) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    workflow_id =
      DeterministicUUID.workflow_uuid(definition.name, metadata, timestamp)

    # Parse steps from definition
    steps =
      (Map.get(definition, :steps) || [])
      |> Enum.map(&WorkflowStep.from_definition/1)

    %__MODULE__{
      id: workflow_id,
      name: Map.get(definition, :name) || raise(ArgumentError, "Workflow name is required"),
      description: Map.get(definition, :description),
      steps: steps,
      dependencies: Map.get(definition, :dependencies, %{}),
      status: :pending,
      metadata: metadata,
      created_at: timestamp,
      updated_at: timestamp,
      version: Map.get(definition, :version) || "1.0.0",
      tags: Map.get(definition, :tags) || [],
      execution_context: execution_context
    }
  end

  @doc """
  Validate workflow structure and dependencies.

  ## Validation Rules

  1. All step IDs must be unique
  2. All dependencies must reference existing steps
  3. No circular dependencies in DAG
  4. Each step has valid agent selection criteria
  5. Workflow name must be non-empty

  ## Returns

  - `:ok` - Workflow is valid
  - `{:error, reason}` - Validation failed with reason

  ## Examples

      iex> definition = %{name: "test", steps: [
      ...>   %{id: "step1", name: "test", agent_pattern: "test-*"}
      ...> ]}
      iex> workflow = Workflow.new(definition)
      iex> Workflow.validate(workflow)
      :ok

      iex> definition = %{name: "test", steps: [
      ...>   %{id: "step1", name: "test", agent_pattern: "test-*"}
      ...> ], dependencies: %{"step1" => ["step1"]}}
      iex> workflow = Workflow.new(definition)
      iex> Workflow.validate(workflow)
      {:error, :circular_dependency}
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = workflow) do
    with :ok <- validate_name(workflow),
         :ok <- validate_steps(workflow),
         :ok <- validate_unique_step_ids(workflow),
         :ok <- validate_dependencies(workflow),
         :ok <- validate_no_circular_dependencies(workflow) do
      :ok
    end
  end

  @doc """
  Update workflow status with timestamp tracking.

  ## Parameters

  - `workflow` - Workflow struct to update
  - `new_status` - New status value

  ## Returns

  `{:ok, updated_workflow}` with updated_at timestamp.

  ## Examples

      iex> definition = %{name: "test", steps: [
      ...>   %{id: "step1", name: "test", agent_pattern: "test-*"}
      ...> ]}
      iex> workflow = Workflow.new(definition)
      iex> {:ok, updated} = Workflow.update_status(workflow, :running)
      iex> updated.status
      :running
      iex> is_struct(updated.updated_at, DateTime)
      true
  """
  @spec update_status(t(), workflow_status()) :: {:ok, t()}
  def update_status(%__MODULE__{} = workflow, new_status) when is_atom(new_status) do
    updated_workflow = %{
      workflow
      | status: new_status,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, updated_workflow}
  end

  @doc """
  Get execution order for workflow steps based on dependencies.

  Returns topologically sorted list of step IDs for execution.
  Steps with no dependencies or satisfied dependencies come first.

  ## Returns

  - `{:ok, [step_id]}` - Ordered list of step IDs
  - `{:error, :circular_dependency}` - Cannot determine order

  ## Examples

      iex> definition = %{name: "test", steps: [
      ...>   %{id: "step1", name: "first", agent_pattern: "test-*"},
      ...>   %{id: "step2", name: "second", agent_pattern: "test-*"},
      ...>   %{id: "step3", name: "third", agent_pattern: "test-*"}
      ...> ], dependencies: %{"step2" => ["step1"], "step3" => ["step2"]}}
      iex> workflow = Workflow.new(definition)
      iex> {:ok, order} = Workflow.execution_order(workflow)
      iex> order
      ["step1", "step2", "step3"]
  """
  @spec execution_order(t()) :: {:ok, [String.t()]} | {:error, :circular_dependency}
  def execution_order(%__MODULE__{steps: steps, dependencies: dependencies}) do
    step_ids = Enum.map(steps, & &1.id)

    case topological_sort(step_ids, dependencies) do
      {:ok, sorted} -> {:ok, sorted}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get workflow execution summary.

  ## Returns

  Map with workflow metadata and execution statistics.

  ## Examples

      iex> definition = %{name: "test", steps: [
      ...>   %{id: "step1", name: "test", agent_pattern: "test-*"}
      ...> ]}
      iex> workflow = Workflow.new(definition, %{created_by: "alpha"})
      iex> summary = Workflow.summary(workflow)
      iex> summary.name
      "test"
      iex> summary.step_count
      1
      iex> summary.status
      :pending
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = workflow) do
    %{
      id: workflow.id,
      name: workflow.name,
      description: workflow.description,
      status: workflow.status,
      step_count: length(workflow.steps),
      dependency_count: map_size(workflow.dependencies),
      version: workflow.version,
      tags: workflow.tags,
      created_at: workflow.created_at,
      updated_at: workflow.updated_at
    }
  end

  # === Private Validation Helpers ===

  @spec validate_name(t()) :: :ok | {:error, :invalid_name}
  defp validate_name(%__MODULE__{name: name}) when is_binary(name) and byte_size(name) > 0,
    do: :ok

  defp validate_name(_), do: {:error, :invalid_name}

  @spec validate_steps(t()) :: :ok | {:error, :no_steps}
  defp validate_steps(%__MODULE__{steps: [_ | _]}), do: :ok
  defp validate_steps(_), do: {:error, :no_steps}

  @spec validate_unique_step_ids(t()) :: :ok | {:error, :duplicate_step_ids}
  defp validate_unique_step_ids(%__MODULE__{steps: steps}) do
    step_ids = Enum.map(steps, & &1.id)
    unique_ids = Enum.uniq(step_ids)

    if length(step_ids) == length(unique_ids) do
      :ok
    else
      {:error, :duplicate_step_ids}
    end
  end

  @spec validate_dependencies(t()) :: :ok | {:error, :invalid_dependency}
  defp validate_dependencies(%__MODULE__{steps: steps, dependencies: dependencies}) do
    step_ids = MapSet.new(Enum.map(steps, & &1.id))

    all_valid? =
      Enum.all?(dependencies, fn {step_id, dep_ids} ->
        # Check step_id exists
        # Check all dependencies exist
        MapSet.member?(step_ids, step_id) and
          Enum.all?(dep_ids, &MapSet.member?(step_ids, &1))
      end)

    if all_valid?, do: :ok, else: {:error, :invalid_dependency}
  end

  @spec validate_no_circular_dependencies(t()) :: :ok | {:error, :circular_dependency}
  defp validate_no_circular_dependencies(%__MODULE__{} = workflow) do
    case execution_order(workflow) do
      {:ok, _order} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # === Topological Sort for Execution Order ===

  @spec topological_sort([String.t()], %{String.t() => [String.t()]}) ::
          {:ok, [String.t()]} | {:error, :circular_dependency}
  defp topological_sort(nodes, edges) do
    # Kahn's algorithm for topological sort
    in_degree = calculate_in_degrees(nodes, edges)
    zero_in_degree = Enum.filter(nodes, fn node -> Map.get(in_degree, node, 0) == 0 end)

    do_topological_sort(zero_in_degree, in_degree, edges, [])
  end

  @spec do_topological_sort([String.t()], map(), map(), [String.t()]) ::
          {:ok, [String.t()]} | {:error, :circular_dependency}
  defp do_topological_sort([], in_degree, _edges, sorted) do
    # Check if all nodes processed
    remaining = Enum.filter(in_degree, fn {_node, degree} -> degree > 0 end)

    if remaining == [] do
      {:ok, Enum.reverse(sorted)}
    else
      {:error, :circular_dependency}
    end
  end

  defp do_topological_sort([node | rest], in_degree, edges, sorted) do
    # Process node with zero in-degree
    new_sorted = [node | sorted]

    # Reduce in-degree of dependent nodes
    dependents = get_dependents(node, edges)
    new_in_degree = reduce_in_degrees(in_degree, dependents)

    # Find new zero in-degree nodes
    new_zero = Enum.filter(dependents, fn dep -> Map.get(new_in_degree, dep) == 0 end)

    do_topological_sort(rest ++ new_zero, new_in_degree, edges, new_sorted)
  end

  @spec calculate_in_degrees([String.t()], %{String.t() => [String.t()]}) :: map()
  defp calculate_in_degrees(nodes, edges) do
    # Initialize all nodes with in-degree 0
    initial = Map.new(nodes, fn node -> {node, 0} end)

    # Count incoming edges for each node
    # edges format: %{"step_id" => ["dep1", "dep2"]}
    # means "step_id depends on dep1 and dep2"
    # so step_id has in-degree = number of dependencies
    Enum.reduce(edges, initial, fn {step_id, deps}, acc ->
      Map.put(acc, step_id, length(deps))
    end)
  end

  @spec get_dependents(String.t(), %{String.t() => [String.t()]}) :: [String.t()]
  defp get_dependents(node, edges) do
    # Find all nodes that depend on this node
    edges
    |> Enum.filter(fn {_step_id, deps} -> node in deps end)
    |> Enum.map(fn {step_id, _deps} -> step_id end)
  end

  @spec reduce_in_degrees(map(), [String.t()]) :: map()
  defp reduce_in_degrees(in_degree, nodes) do
    Enum.reduce(nodes, in_degree, fn node, acc ->
      Map.update(acc, node, 0, &max(&1 - 1, 0))
    end)
  end
end
