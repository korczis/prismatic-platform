defmodule LIR.Case do
  @moduledoc """
  Low-Level Intermediate Representation (LIR) - DAG Assembly Layer.

  LIR represents the lowest level of the IR hierarchy before PVM bytecode.
  This is essentially the existing IR.Case refactored as LIR.

  LIR captures:
  - **DAG Structure**: Nodes and edges forming a directed acyclic graph
  - **Execution Order**: Topological ordering constraints
  - **Data Flow**: Artifact dependencies between nodes
  - **Metadata**: Compilation provenance and tracing information

  LIR is designed to be:
  - Direct mapping to PVM (1:1 node-to-instruction in simple cases)
  - Optimizable (dead code elimination, operation fusion)
  - Validatable (DAG properties, type consistency)
  - Traceable (links back to MIR and HIR)

  ## Transformation Pipeline

  ```
  HIR → MIR → LIR → PVM → Execution
              ↑     ↓      ↓
           Plan   Graph  Code  Results
  ```

  ## Relationship to IR.Case

  LIR.Case is currently a wrapper around IR.Case with additional metadata
  for MIR/HIR traceability. In the future, IR.Case may be fully replaced by LIR.Case.

  ## Example

  ```elixir
  %LIR.Case{
    id: "lir-workflow-001",
    version: "1.0.0",
    mir_id: "mir-workflow-001",
    pilot_scenario: "compiled_from_mir_comprehensive",
    nodes: [
      %LIR.Node{
        id: "op_email_breaches",
        kind: :transform,
        op: "check_email_breaches",
        inputs: [%{from: "external", artifact: "email"}],
        outputs: [%{artifact: "email_breaches", type: :json}]
      },
      %LIR.Node{
        id: "op_analyze_risk",
        kind: :transform,
        op: "analyze_risk",
        inputs: [%{from: "op_email_breaches", artifact: "email_breaches"}],
        outputs: [%{artifact: "risk_analysis", type: :json}]
      }
    ],
    edges: [
      %LIR.Edge{
        from: "op_email_breaches",
        to: "op_analyze_risk",
        artifact: "email_breaches"
      }
    ],
    outputs: [
      %{from: "op_analyze_risk", artifact: "risk_analysis", as: "risk_report"}
    ]
  }
  ```
  """

  # LIR.Case delegates to IR.Case for now, with additional MIR tracking
  @enforce_keys [:id, :version, :pilot_scenario, :nodes, :edges, :outputs]
  defstruct [
    :id,
    :version,
    :created_at,
    :mir_id,
    :pilot_scenario,
    :metadata,
    :nodes,
    :edges,
    :outputs
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          version: String.t(),
          created_at: DateTime.t(),
          mir_id: String.t() | nil,
          pilot_scenario: String.t(),
          metadata: metadata(),
          nodes: [LIR.Node.t()],
          edges: [LIR.Edge.t()],
          outputs: [output_ref()]
        }

  @type metadata :: %{
          compiled_at: DateTime.t(),
          compiler_version: String.t(),
          strategy: atom() | nil,
          phase_count: pos_integer() | nil,
          hir_id: String.t() | nil
        }

  @type output_ref :: %{
          from: String.t(),
          artifact: String.t(),
          as: String.t()
        }

  @doc """
  Creates a new LIR Case with default values.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> LIR.Case.new(arg_1)
    result

    iex> LIR.Case.new(arg_2)
    result

    iex> LIR.Case.new(arg_3)
    result
  """
  def new(attrs \\ []) do
    struct!(__MODULE__, [created_at: DateTime.utc_now() |> DateTime.truncate(:second)] ++ attrs)
  end

  @doc """
  Validates LIR Case structure.

  Delegates to LIR.Validator.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> LIR.Case.validate(match_1)
    result

    iex> LIR.Case.validate(match_2)
    result

    iex> LIR.Case.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = lir_case) do
    LIR.Validator.validate(lir_case)
  end

  @doc """
  Compiles LIR Case to PVM Program.

  This is the final transformation in the pipeline: LIR → PVM.

  Returns `{:ok, pvm_program}` or `{:error, reason}`.
  """
  @spec compile_to_pvm(t()) :: {:ok, PVM.Program.t()} | {:error, String.t()}
  @doc """
  Executes compile to pvm.

    iex> LIR.Case.compile_to_pvm(match_1)
    result

    iex> LIR.Case.compile_to_pvm(match_2)
    result

    iex> LIR.Case.compile_to_pvm(match_3)
    result
  """
  def compile_to_pvm(%__MODULE__{} = lir_case) do
    case validate(lir_case) do
      :ok ->
        # Use existing PVM.Compiler which already compiles IR → PVM
        # We just need to convert LIR.Case → IR.Case format
        ir_case = to_ir_case(lir_case)
        PVM.Compiler.compile(ir_case)

      {:error, reasons} ->
        {:error, "Validation failed: #{Enum.join(reasons, ", ")}"}
    end
  end

  @doc """
  Converts LIR.Case to IR.Case for PVM compilation.

  This is a compatibility layer until PVM.Compiler is updated to work directly with LIR.
  """
  @spec to_ir_case(t()) :: IR.Case.t()
  @doc """
  Converts to ir case.

    iex> LIR.Case.to_ir_case(match_1)
    converted_value

    iex> LIR.Case.to_ir_case(match_2)
    converted_value

    iex> LIR.Case.to_ir_case(match_3)
    converted_value
  """
  def to_ir_case(%__MODULE__{} = lir_case) do
    %IR.Case{
      case_id: lir_case.id,
      version: lir_case.version,
      created_at: lir_case.created_at,
      pilot_scenario: lir_case.pilot_scenario,
      metadata: convert_metadata(lir_case.metadata),
      nodes: Enum.map(lir_case.nodes, &LIR.Node.to_ir_node/1),
      edges: Enum.map(lir_case.edges, &LIR.Edge.to_ir_edge/1),
      outputs: lir_case.outputs
    }
  end

  @doc """
  Converts IR.Case to LIR.Case.

  This allows existing IR cases to be used in the HIR/MIR/LIR pipeline.
  """
  @spec from_ir_case(IR.Case.t()) :: t()
  @doc """
  Creates from ir case.

    iex> LIR.Case.from_ir_case(match_1)
    created_value

    iex> LIR.Case.from_ir_case(match_2)
    created_value

    iex> LIR.Case.from_ir_case(match_3)
    created_value
  """
  def from_ir_case(%IR.Case{} = ir_case) do
    %__MODULE__{
      id: ir_case.case_id,
      version: ir_case.version,
      created_at: ir_case.created_at,
      mir_id: nil,
      pilot_scenario: ir_case.pilot_scenario,
      metadata: convert_ir_metadata(ir_case.metadata),
      nodes: Enum.map(ir_case.nodes, &LIR.Node.from_ir_node/1),
      edges: Enum.map(ir_case.edges, &LIR.Edge.from_ir_edge/1),
      outputs: ir_case.outputs
    }
  end

  # Metadata conversion helpers

  defp convert_metadata(nil), do: %{author: :human, source: "lir_compiler", tags: []}

  defp convert_metadata(metadata) do
    %{
      author: :llm,
      source: "lir_compiler_v#{Map.get(metadata, :compiler_version, "1.0.0")}",
      tags: [
        "strategy:#{Map.get(metadata, :strategy, "unknown")}",
        "phases:#{Map.get(metadata, :phase_count, 0)}"
      ]
    }
  end

  defp convert_ir_metadata(nil), do: nil

  defp convert_ir_metadata(metadata) do
    %{
      compiled_at: PrismaticStorage.Core.DeterministicIds.compiled_at(metadata),
      compiler_version: "1.0.0",
      strategy: nil,
      phase_count: nil,
      hir_id: nil,
      original_author: Map.get(metadata, :author),
      original_source: Map.get(metadata, :source)
    }
  end
end
