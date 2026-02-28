defmodule Prismatic.Orchestration.Canonical.IRCase do
  @moduledoc """
  Canonical IR Case representation for orchestration.

  An IR Case represents a complete investigation workflow as a declarative DAG,
  bridging to the existing `prismatic_ir_pvm` IR.Case infrastructure while providing
  a clean canonical interface.

  ## Structure

  - **case_id** - Unique identifier (UUID)
  - **session_id** - Parent session identifier
  - **entities** - Investigation targets (subjects, companies, people)
  - **hypotheses** - Investigation goals and questions
  - **tasks** - Jobs/operations to execute
  - **invariants** - Constraints and validation rules
  - **created_at** - Timestamp

  ## Compilation Targets

  - **HIR (High-Level IR)** - User intent + strategy
  - **LIR (Low-Level IR)** - Execution-ready DAG
  - **Workflow** - CrossDomain.Workflow format
  - **DAG Plan** - DAGExecutor format

  ## Example

      %IRCase{
        case_id: "ir-case-123",
        session_id: "sess-456",
        entities: [%{type: :email, value: "test@example.com"}],
        hypotheses: ["Investigate email security"],
        tasks: [
          %{id: "task-1", type: :osint, operation: :email_breach_check},
          %{id: "task-2", type: :analysis, operation: :risk_assessment}
        ],
        invariants: %{max_cost: 100, timeout_ms: 30_000}
      }

  """

  @enforce_keys [:case_id, :session_id, :entities, :tasks]
  defstruct [
    :case_id,
    :session_id,
    :entities,
    :hypotheses,
    :tasks,
    :invariants,
    :created_at
  ]

  @type entity :: %{type: atom(), value: term()}
  @type hypothesis :: String.t()
  @type task :: %{id: String.t(), type: atom(), operation: atom(), dependencies: [String.t()]}
  @type invariants :: %{optional(atom()) => term()}

  @type t :: %__MODULE__{
          case_id: String.t(),
          session_id: String.t(),
          entities: [entity()],
          hypotheses: [hypothesis()],
          tasks: [task()],
          invariants: invariants(),
          created_at: DateTime.t()
        }

  @doc """
  Build IR Case from raw input.

  Converts raw input into canonical IR Case structure with proper entities,
  hypotheses, and tasks.

  ## Parameters

  - `raw_input` - Raw input map with identifier, type, etc.
  - `session_id` - Parent session identifier

  ## Returns

  - `{:ok, ir_case}` - Success
  - `{:error, reason}` - Validation error

  ## Examples

      iex> IRCase.from_input(%{identifier: "test@example.com", identifier_type: :email}, "sess-123")
      {:ok, %IRCase{entities: [%{type: :email, value: "test@example.com"}], ...}}

  """
  @spec from_input(term(), String.t()) :: {:ok, t()} | {:error, term()}
  def from_input(raw_input, _session_id) when not is_map(raw_input) do
    {:error, :invalid_input_type}
  end

  def from_input(raw_input, session_id) when is_map(raw_input) and is_binary(session_id) do
    case validate_input(raw_input) do
      :ok ->
        case_id = "ir-case-" <> Ecto.UUID.generate()

        # Extract entities from input
        entities = extract_entities(raw_input)

        # Generate hypotheses based on identifier type
        hypotheses = generate_hypotheses(raw_input)

        # Build task DAG based on identifier type and priority
        tasks = build_task_dag(raw_input, entities)

        # Extract constraints
        invariants = extract_invariants(raw_input)

        ir_case = %__MODULE__{
          case_id: case_id,
          session_id: session_id,
          entities: entities,
          hypotheses: hypotheses,
          tasks: tasks,
          invariants: invariants,
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, ir_case}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compile IR Case to HIR (High-Level IR).

  Converts canonical IR Case to prismatic_ir_pvm HIR.Workflow format.

  ## Returns

  - `{:ok, hir_workflow}` - Success
  - `{:error, reason}` - Compilation error

  """
  @spec to_hir(t()) :: {:ok, map()} | {:error, term()}
  def to_hir(%__MODULE__{} = ir_case) do
    # Convert to HIR.Workflow structure
    # This bridges to existing prismatic_ir_pvm infrastructure
    hir_workflow = %{
      id: "hir-#{ir_case.case_id}",
      goal: List.first(ir_case.hypotheses) || "Investigation",
      strategy: :comprehensive,
      inputs: Enum.map(ir_case.entities, &entity_to_input/1),
      outputs: [%{name: "report", type: :epistemic_report}],
      constraints: ir_case.invariants || %{}
    }

    {:ok, hir_workflow}
  end

  @doc """
  Compile IR Case to LIR (Low-Level IR).

  Converts canonical IR Case to prismatic_ir_pvm LIR.Case format.

  ## Returns

  - `{:ok, lir_case}` - Success
  - `{:error, reason}` - Compilation error

  """
  @spec to_lir(t()) :: {:ok, map()} | {:error, term()}
  def to_lir(%__MODULE__{} = ir_case) do
    # Convert to LIR.Case structure (execution-ready DAG)
    lir_case = %{
      case_id: ir_case.case_id,
      nodes: Enum.map(ir_case.tasks, &task_to_node/1),
      edges: extract_edges_from_tasks(ir_case.tasks)
    }

    {:ok, lir_case}
  end

  @doc """
  Compile IR Case to Workflow format.

  Converts canonical IR Case to CrossDomain.Workflow format for WorkflowEngine.

  ## Returns

  - `{:ok, workflow}` - Success
  - `{:error, reason}` - Compilation error

  """
  @spec to_workflow(t()) :: {:ok, Prismatic.CrossDomain.Workflow.t()} | {:error, term()}
  def to_workflow(%__MODULE__{} = ir_case) do
    # Convert to CrossDomain.Workflow structure
    workflow = %Prismatic.CrossDomain.Workflow{
      id: "workflow-#{ir_case.case_id}",
      name: "Canonical Investigation: #{ir_case.case_id}",
      description: "IR Case #{ir_case.case_id} investigation workflow",
      steps: Enum.map(ir_case.tasks, &task_to_step/1),
      context: %{
        case_id: ir_case.case_id,
        session_id: ir_case.session_id,
        entities: ir_case.entities
      },
      status: :pending
    }

    {:ok, workflow}
  end

  # === Private Implementation ===

  @spec validate_input(map()) :: :ok | {:error, term()}
  defp validate_input(raw_input) do
    cond do
      not is_map(raw_input) ->
        {:error, :invalid_input_type}

      not Map.has_key?(raw_input, :identifier) ->
        {:error, :missing_identifier}

      not Map.has_key?(raw_input, :identifier_type) ->
        {:error, :missing_identifier_type}

      true ->
        :ok
    end
  end

  @spec extract_entities(map()) :: [entity()]
  defp extract_entities(%{identifier: identifier, identifier_type: identifier_type}) do
    [
      %{
        type: identifier_type,
        value: identifier
      }
    ]
  end

  defp extract_entities(_input), do: []

  @spec generate_hypotheses(map()) :: [hypothesis()]
  defp generate_hypotheses(%{identifier_type: :email}) do
    ["Investigate email security and reputation"]
  end

  defp generate_hypotheses(%{identifier_type: :ico}) do
    ["Investigate Czech business entity"]
  end

  defp generate_hypotheses(%{identifier_type: :domain}) do
    ["Investigate domain ownership and security"]
  end

  defp generate_hypotheses(_input) do
    ["General OSINT investigation"]
  end

  @spec build_task_dag(map(), [entity()]) :: [task()]
  defp build_task_dag(%{identifier_type: :email}, _entities) do
    # Email investigation task DAG
    [
      %{
        id: "task-osint-email",
        type: :osint,
        operation: :email_breach_check,
        dependencies: []
      },
      %{
        id: "task-analysis-risk",
        type: :analysis,
        operation: :risk_assessment,
        dependencies: ["task-osint-email"]
      }
    ]
  end

  defp build_task_dag(%{identifier_type: :ico}, _entities) do
    # Czech business investigation task DAG
    [
      %{
        id: "task-osint-business",
        type: :osint,
        operation: :business_registry_lookup,
        dependencies: []
      },
      %{
        id: "task-analysis-compliance",
        type: :analysis,
        operation: :compliance_check,
        dependencies: ["task-osint-business"]
      }
    ]
  end

  defp build_task_dag(_input, _entities) do
    # Generic task DAG
    [
      %{
        id: "task-osint-generic",
        type: :osint,
        operation: :multi_source_search,
        dependencies: []
      }
    ]
  end

  @spec extract_invariants(map()) :: invariants()
  defp extract_invariants(input) do
    %{
      max_cost: Map.get(input, :max_cost, 1000),
      timeout_ms: Map.get(input, :timeout_ms, 300_000),
      priority: Map.get(input, :priority, :normal)
    }
  end

  @spec entity_to_input(entity()) :: map()
  defp entity_to_input(%{type: type, value: value}) do
    %{
      name: Atom.to_string(type),
      type: type,
      value: value
    }
  end

  @spec task_to_node(task()) :: map()
  defp task_to_node(%{id: id, type: type, operation: operation}) do
    %{
      id: id,
      kind: type,
      op: operation,
      params: %{},
      outputs: []
    }
  end

  @spec extract_edges_from_tasks([task()]) :: [map()]
  defp extract_edges_from_tasks(tasks) do
    Enum.flat_map(tasks, fn task ->
      Enum.map(task.dependencies, fn dep ->
        %{
          from: dep,
          to: task.id,
          type: :data_flow
        }
      end)
    end)
  end

  @spec task_to_step(task()) :: map()
  defp task_to_step(%{id: id, type: type, operation: operation, dependencies: dependencies}) do
    %{
      id: id,
      type: map_type_to_step_type(type),
      agent_requirements: [operation_to_agent(operation)],
      data: %{operation: operation},
      dependencies: dependencies
    }
  end

  @spec map_type_to_step_type(atom()) :: atom()
  defp map_type_to_step_type(:osint), do: :agent
  defp map_type_to_step_type(:analysis), do: :agent
  defp map_type_to_step_type(:storage), do: :storage
  defp map_type_to_step_type(_type), do: :agent

  @spec operation_to_agent(atom()) :: String.t()
  defp operation_to_agent(:email_breach_check), do: "email-intelligence-specialist"
  defp operation_to_agent(:business_registry_lookup), do: "czech-business-intelligence-specialist"
  defp operation_to_agent(:risk_assessment), do: "risk-intelligence-commander"
  defp operation_to_agent(:compliance_check), do: "compliance-specialist"
  defp operation_to_agent(_operation), do: "osint-engines-specialist"
end
