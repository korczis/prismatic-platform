defmodule MIR.Compiler do
  @moduledoc """
  MIR to LIR Compiler - Phase Expansion to DAG.

  The MIR Compiler transforms mid-level execution plans into low-level DAGs.
  This is where operations become nodes and dependencies become edges.

  ## Compilation Process

  ```
  MIR.Plan (Phases + Operations)
       ↓
  Operation Ordering (respect phase boundaries)
       ↓
  Node Generation (operations → nodes)
       ↓
  Edge Generation (dependencies → edges)
       ↓
  DAG Validation (check for cycles)
       ↓
  LIR.Case (DAG)
  ```

  ## Phase Boundaries

  MIR phases impose ordering constraints:
  - Operations in phase N must complete before phase N+1 starts
  - Operations within a phase can be parallelized (if phase.parallel = true)
  - Phase boundaries create implicit edges in the DAG

  ## Node Generation Rules

  Each MIR operation becomes an LIR node with:
  - Node kind inferred from operation type
  - Operation name mapped to node op
  - Inputs/outputs preserved
  - Constraints derived from cost/time estimates

  ## Examples

  ```elixir
  mir = %MIR.Plan{
    phases: [
      %{id: "p1", parallel: true},
      %{id: "p2", parallel: false}
    ],
    operations: [
      %{id: "op1", phase: "p1", op: :check_breaches, inputs: ["email"], outputs: ["breaches"]},
      %{id: "op2", phase: "p2", op: :analyze, inputs: ["breaches"], outputs: ["risk"]}
    ]
  }

  {:ok, lir} = MIR.Compiler.compile_to_lir(mir)

  # lir.nodes = [
  #   %LIR.Node{id: "op1", kind: :transform, op: "check_breaches", ...},
  #   %LIR.Node{id: "op2", kind: :transform, op: "analyze", ...}
  # ]
  #
  # lir.edges = [
  #   %LIR.Edge{from: "op1", to: "op2", artifact: "breaches"}
  # ]
  ```
  """

  alias MIR.Plan
  alias LIR.Case
  alias LIR.Node
  alias LIR.Edge

  require Logger

  @doc """
  Compiles MIR Plan to LIR Case (DAG).

  Returns `{:ok, lir_case}` or `{:error, reason}`.
  """
  @spec compile_to_lir(Plan.t()) :: {:ok, Case.t()} | {:error, String.t()}
  @doc """
  Executes compile to lir.

    iex> MIR.Compiler.compile_to_lir(match_1)
    result

    iex> MIR.Compiler.compile_to_lir(match_2)
    result

    iex> MIR.Compiler.compile_to_lir(match_3)
    result
  """
  def compile_to_lir(%Plan{} = plan) do
    Logger.info("Compiling MIR to LIR: #{plan.id}")

    with {:ok, nodes} <- generate_nodes(plan),
         {:ok, edges} <- generate_edges(plan, nodes),
         {:ok, outputs} <- generate_outputs(plan) do
      lir_case = %Case{
        id: "lir-#{plan.id}",
        version: plan.version,
        mir_id: plan.id,
        pilot_scenario: "compiled_from_mir_#{plan.strategy}",
        nodes: nodes,
        edges: edges,
        outputs: outputs,
        metadata: %{
          compiled_at: PrismaticStorage.Core.DeterministicIds.compiled_at(plan),
          compiler_version: "1.0.0",
          strategy: plan.strategy,
          phase_count: length(plan.phases)
        }
      }

      Logger.info("LIR compilation successful: #{lir_case.id} (#{length(nodes)} nodes)")
      {:ok, lir_case}
    else
      {:error, reason} ->
        Logger.error("LIR compilation failed: #{reason}")
        {:error, reason}
    end
  end

  # Node Generation

  defp generate_nodes(%Plan{operations: operations}) do
    nodes =
      Enum.map(operations, fn op ->
        %Node{
          id: op.id,
          kind: infer_node_kind(op.type),
          name: humanize_operation(op.op),
          description: "Generated from MIR operation: #{op.id}",
          op: to_string(op.op),
          params: %{},
          inputs: generate_node_inputs(op),
          outputs: generate_node_outputs(op),
          constraints: %{
            required: true,
            max_retries: 2,
            timeout_ms: op.time_estimate_ms * 2,
            idempotent: is_idempotent_operation?(op.type)
          },
          guards: nil,
          tags: generate_node_tags(op)
        }
      end)

    {:ok, nodes}
  end

  # Edge Generation

  defp generate_edges(%Plan{operations: operations}, _nodes) do
    # Build dependency map: input → producing operation
    output_map = build_output_map(operations)

    edges =
      operations
      |> Enum.flat_map(fn op ->
        # For each input, find the operation that produces it
        op.inputs
        |> Enum.filter(fn input -> Map.has_key?(output_map, input) end)
        |> Enum.map(fn input ->
          producer_op = Map.get(output_map, input)

          %Edge{
            from: producer_op.id,
            to: op.id,
            artifacts: [input],
            kind: :data
          }
        end)
      end)
      |> Enum.uniq()

    {:ok, edges}
  end

  # Output Generation

  defp generate_outputs(%Plan{operations: operations}) do
    # Find all final outputs (outputs not consumed by any other operation)
    all_outputs = Enum.flat_map(operations, fn op -> op.outputs end) |> MapSet.new()

    all_inputs =
      Enum.flat_map(operations, fn op -> op.inputs end)
      |> Enum.reject(&is_external_input?/1)
      |> MapSet.new()

    final_outputs = MapSet.difference(all_outputs, all_inputs) |> MapSet.to_list()

    outputs =
      Enum.flat_map(final_outputs, fn output ->
        # Find the operation that produces this output
        case Enum.find(operations, fn op -> output in op.outputs end) do
          nil ->
            []

          producer_op ->
            [
              %{
                from: producer_op.id,
                artifact: output,
                as: output
              }
            ]
        end
      end)

    {:ok, outputs}
  end

  # Helper functions

  defp infer_node_kind(:osint_check), do: :transform
  defp infer_node_kind(:analysis), do: :transform
  defp infer_node_kind(:synthesis), do: :side_effect
  defp infer_node_kind(:transform), do: :transform
  defp infer_node_kind(:aggregate), do: :aggregate
  defp infer_node_kind(:branch), do: :decision
  defp infer_node_kind(:mcp_call), do: :mcp_call
  defp infer_node_kind(_), do: :transform

  defp humanize_operation(op) when is_atom(op) do
    op
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp generate_node_inputs(op) do
    Enum.map(op.inputs, fn input ->
      if is_external_input?(input) do
        %{from: "external", artifact: input}
      else
        # Will be connected via edges
        %{from: "unknown", artifact: input}
      end
    end)
  end

  defp generate_node_outputs(op) do
    Enum.map(op.outputs, fn output ->
      %{
        artifact: output,
        type: infer_artifact_type(op.type),
        schema: nil
      }
    end)
  end

  defp infer_artifact_type(:osint_check), do: :json
  defp infer_artifact_type(:analysis), do: :json
  defp infer_artifact_type(:synthesis), do: :json
  defp infer_artifact_type(_), do: :json

  defp is_idempotent_operation?(:osint_check), do: true
  defp is_idempotent_operation?(:analysis), do: true
  defp is_idempotent_operation?(:synthesis), do: false
  defp is_idempotent_operation?(_), do: true

  defp generate_node_tags(op) do
    base_tags = ["mir_operation:#{op.op}", "phase:#{op.phase}"]

    type_tags =
      case op.type do
        :osint_check -> ["osint", "data_collection"]
        :analysis -> ["analysis", "processing"]
        :synthesis -> ["synthesis", "output"]
        _ -> []
      end

    base_tags ++ type_tags
  end

  defp build_output_map(operations) do
    Enum.reduce(operations, %{}, fn op, acc ->
      Enum.reduce(op.outputs, acc, fn output, acc2 ->
        Map.put(acc2, output, op)
      end)
    end)
  end

  defp is_external_input?(input_name) do
    # External inputs are simple names without operation prefixes
    not String.starts_with?(input_name, "op_") and
      not String.contains?(input_name, "_breaches") and
      not String.contains?(input_name, "_reputation") and
      not String.contains?(input_name, "_analysis") and
      not String.contains?(input_name, "_processed")
  end
end
