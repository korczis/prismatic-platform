defmodule MIR.Plan do
  @moduledoc """
  Mid-Level Intermediate Representation (MIR) - Execution Plan Layer.

  MIR represents the middle layer in the IR hierarchy. It captures:
  - **Execution Phases**: Logical grouping of operations (collection, analysis, synthesis)
  - **Operations**: Concrete operations with specific inputs/outputs
  - **Type Constraints**: Type requirements for operation inputs/outputs
  - **Cost Estimates**: Estimated cost and time for execution
  - **Dependencies**: Operation dependencies within and across phases

  MIR is designed to be:
  - Phase-organized (clear execution structure)
  - Type-aware (operations have type constraints)
  - Cost-conscious (tracks estimated resource usage)
  - Optimization-ready (operations can be reordered within phases)

  ## Transformation Pipeline

  ```
  HIR → MIR → LIR → PVM → Execution
       ↑     ↓      ↓      ↓
    Intent  Plan  Graph  Code  Results
  ```

  ## Example

  ```elixir
  %MIR.Plan{
    id: "mir-workflow-001",
    version: "1.0.0",
    hir_id: "hir-workflow-001",
    strategy: :comprehensive,
    phases: [
      %{id: "p1_collection", name: "Data Collection", parallel: true},
      %{id: "p2_analysis", name: "Analysis", parallel: false},
      %{id: "p3_synthesis", name: "Synthesis", parallel: false}
    ],
    operations: [
      %{
        id: "op_email_breaches",
        phase: "p1_collection",
        op: :check_email_breaches,
        inputs: ["email"],
        outputs: ["email_breaches"],
        type: :osint_check,
        cost_estimate: 0.0,
        time_estimate_ms: 2000
      },
      %{
        id: "op_analyze_risk",
        phase: "p2_analysis",
        op: :analyze_risk,
        inputs: ["email_breaches", "email_reputation"],
        outputs: ["risk_analysis"],
        type: :analysis,
        cost_estimate: 0.0,
        time_estimate_ms: 1000
      }
    ],
    type_constraints: %{
      "email_breaches" => {:type, :json},
      "risk_analysis" => {:type, :json}
    },
    cost_estimate: %{
      total_cost_usd: 0.0,
      estimated_time_ms: 3000,
      operation_count: 2
    }
  }
  ```

  ## Phase Organization

  Phases provide logical grouping and control parallelism:
  - **parallel: true** - Operations in this phase can run in parallel
  - **parallel: false** - Operations must run sequentially
  - **required: true** - Phase must complete successfully
  - **required: false** - Phase is optional (can fail without aborting)

  ## Operation Types

  - `:osint_check` - OSINT data collection operation
  - `:analysis` - Data analysis operation
  - `:synthesis` - Output synthesis operation
  - `:transform` - Generic transformation
  - `:aggregate` - Combine multiple inputs
  """

  @enforce_keys [:id, :version, :hir_id, :strategy, :phases, :operations]
  defstruct [
    :id,
    :version,
    :hir_id,
    :strategy,
    :phases,
    :operations,
    :type_constraints,
    :cost_estimate,
    :metadata
  ]

  @type phase :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          parallel: boolean(),
          required: boolean()
        }

  @type operation :: %{
          id: String.t(),
          phase: String.t(),
          op: atom(),
          inputs: [String.t()],
          outputs: [String.t()],
          type: operation_type(),
          cost_estimate: float(),
          time_estimate_ms: pos_integer()
        }

  @type operation_type ::
          :osint_check
          | :analysis
          | :synthesis
          | :transform
          | :aggregate
          | :branch
          | :mcp_call

  @type type_constraint :: {:type, atom()} | {:refined, atom(), (any() -> boolean())}

  @type cost_estimate :: %{
          total_cost_usd: float(),
          estimated_time_ms: pos_integer(),
          operation_count: pos_integer(),
          within_budget: boolean(),
          within_time: boolean()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          version: String.t(),
          hir_id: String.t(),
          strategy: atom(),
          phases: [phase()],
          operations: [operation()],
          type_constraints: %{String.t() => type_constraint()},
          cost_estimate: cost_estimate(),
          metadata: map()
        }

  @doc """
  Creates a new MIR Plan with default values.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> MIR.Plan.new(arg_1)
    result

    iex> MIR.Plan.new(arg_2)
    result

    iex> MIR.Plan.new(arg_3)
    result
  """
  def new(attrs \\ []) do
    defaults = [
      type_constraints: %{},
      cost_estimate: %{
        total_cost_usd: 0.0,
        estimated_time_ms: 0,
        operation_count: 0,
        within_budget: true,
        within_time: true
      },
      metadata: %{}
    ]

    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Validates MIR Plan structure.

  Returns `:ok` if valid, `{:error, reasons}` otherwise.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> MIR.Plan.validate(match_1)
    result

    iex> MIR.Plan.validate(match_2)
    result

    iex> MIR.Plan.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = plan) do
    errors = []

    errors = validate_phases(plan.phases, errors)
    errors = validate_operations(plan.operations, plan.phases, errors)
    errors = validate_operation_dependencies(plan.operations, errors)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  @doc """
  Compiles MIR Plan to LIR Case (DAG).

  This is the second transformation in the pipeline: MIR → LIR.
  Operations are converted to nodes and edges in a DAG.

  Returns `{:ok, lir_case}` or `{:error, reason}`.
  """
  @spec compile_to_lir(t()) :: {:ok, LIR.Case.t()} | {:error, String.t()}
  @doc """
  Executes compile to lir.

    iex> MIR.Plan.compile_to_lir(match_1)
    result

    iex> MIR.Plan.compile_to_lir(match_2)
    result

    iex> MIR.Plan.compile_to_lir(match_3)
    result
  """
  def compile_to_lir(%__MODULE__{} = plan) do
    case validate(plan) do
      :ok ->
        MIR.Compiler.compile_to_lir(plan)

      {:error, reasons} ->
        {:error, "Validation failed: #{Enum.join(reasons, ", ")}"}
    end
  end

  @doc """
  Returns list of operations in a specific phase.
  """
  @spec operations_in_phase(t(), String.t()) :: [operation()]
  @doc """
  Executes operations in phase.

    iex> MIR.Plan.operations_in_phase(%nil{}, "id_1")
    result

    iex> MIR.Plan.operations_in_phase(%nil{}, "id_2")
    result

    iex> MIR.Plan.operations_in_phase(%nil{}, "id_3")
    result
  """
  def operations_in_phase(%__MODULE__{operations: operations}, phase_id) do
    Enum.filter(operations, fn op -> op.phase == phase_id end)
  end

  @doc """
  Returns phases in execution order.
  """
  @spec phases_in_order(t()) :: [phase()]
  @doc """
  Executes phases in order.

    iex> MIR.Plan.phases_in_order(%nil{})
    result

    iex> MIR.Plan.phases_in_order(%nil{})
    result

    iex> MIR.Plan.phases_in_order(%nil{})
    result
  """
  def phases_in_order(%__MODULE__{phases: phases}), do: phases

  @doc """
  Calculates critical path (longest execution path).
  """
  @spec critical_path_time(t()) :: pos_integer()
  def critical_path_time(%__MODULE__{phases: phases, operations: operations}) do
    Enum.reduce(phases, 0, fn phase, acc ->
      phase_ops = Enum.filter(operations, fn op -> op.phase == phase.id end)

      phase_time =
        if phase.parallel do
          # Parallel phase: max time of any operation
          Enum.map(phase_ops, & &1.time_estimate_ms) |> Enum.max(fn -> 0 end)
        else
          # Sequential phase: sum of all operation times
          Enum.sum(Enum.map(phase_ops, & &1.time_estimate_ms))
        end

      acc + phase_time
    end)
  end

  # Private validation functions

  defp validate_phases(phases, errors) when is_list(phases) and phases != [] do
    phase_ids = Enum.map(phases, & &1.id)
    duplicate_ids = phase_ids -- Enum.uniq(phase_ids)

    if Enum.empty?(duplicate_ids) do
      errors
    else
      ["Duplicate phase IDs: #{Enum.join(duplicate_ids, ", ")}" | errors]
    end
  end

  defp validate_phases(_, errors), do: ["At least one phase is required" | errors]

  defp validate_operations(operations, phases, errors)
       when is_list(operations) and operations != [] do
    phase_ids = Enum.map(phases, & &1.id) |> MapSet.new()

    Enum.reduce(operations, errors, fn op, acc ->
      cond do
        not Map.has_key?(op, :id) ->
          ["Operation missing :id field" | acc]

        not Map.has_key?(op, :phase) ->
          ["Operation #{op.id} missing :phase field" | acc]

        not MapSet.member?(phase_ids, op.phase) ->
          ["Operation #{op.id} references unknown phase: #{op.phase}" | acc]

        not Map.has_key?(op, :op) ->
          ["Operation #{op.id} missing :op field" | acc]

        not is_list(Map.get(op, :inputs)) ->
          ["Operation #{op.id} :inputs must be a list" | acc]

        not is_list(Map.get(op, :outputs)) ->
          ["Operation #{op.id} :outputs must be a list" | acc]

        true ->
          acc
      end
    end)
  end

  defp validate_operations(_, _, errors), do: ["At least one operation is required" | errors]

  defp validate_operation_dependencies(operations, errors) do
    # Build map of all outputs
    all_outputs =
      Enum.flat_map(operations, fn op -> op.outputs end)
      |> MapSet.new()

    # Check that all inputs (except external inputs) are produced by some operation
    Enum.reduce(operations, errors, fn op, acc ->
      undefined_inputs =
        Enum.reject(op.inputs, fn input ->
          # Input is either an external input or produced by another operation
          is_external_input?(input) or MapSet.member?(all_outputs, input)
        end)

      if Enum.empty?(undefined_inputs) do
        acc
      else
        [
          "Operation #{op.id} has undefined inputs: #{Enum.join(undefined_inputs, ", ")}" | acc
        ]
      end
    end)
  end

  defp is_external_input?(input_name) do
    # External inputs are typically simple names without prefixes
    # (e.g., "email", "person_name", not "op_email_breaches")
    not String.contains?(input_name, "_") or
      not String.starts_with?(input_name, "op_")
  end
end
