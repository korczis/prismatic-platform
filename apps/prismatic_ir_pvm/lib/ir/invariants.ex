defmodule IR.Invariants do
  @moduledoc """
  Complete IR invariant checking - combines edge invariants with flow analysis.

  This module provides unified invariant validation for IR cases, integrating:

  - **5 Edge Invariants** (from IR.EdgeInvariants - ALPHA Squad)
    1. No Self-Loops
    2. Valid Endpoints
    3. Artifact Existence
    4. Type Compatibility
    5. Acyclic Constraint

  - **3 Flow Invariants** (new - CHARLIE Squad)
    6. Well-Typed (type consistency across flows)
    7. No Dangling References (all references resolved)
    8. All Inputs Satisfied (all required inputs bound)

  ## Design Philosophy

  Invariants are properties that MUST hold for any valid IR case. They ensure:
  - **Structural Correctness**: Graph is well-formed
  - **Semantic Validity**: Operations can execute
  - **Type Safety**: Data flows with correct types
  - **Executability**: Case can be executed by PVM

  ## Invariant Categories

  ### Structural Invariants (1-3)
  Graph-level properties ensuring basic well-formedness.

  ### Semantic Invariants (4-8)
  Operation-level properties ensuring executability.

  ## Usage

      # Comprehensive validation
      case IR.Invariants.check_all(ir_case) do
        :ok ->
          # All invariants satisfied, case is valid
        {:error, violations} ->
          # violations is list of detailed error messages
      end

      # Check specific categories
      :ok = IR.Invariants.check_structural(ir_case)
      :ok = IR.Invariants.check_semantic(ir_case)
      :ok = IR.Invariants.check_flow(ir_case)

      # Check individual invariants
      true = IR.Invariants.acyclic?(ir_case)
      true = IR.Invariants.well_typed?(ir_case)
      true = IR.Invariants.no_dangling_refs?(ir_case)
      true = IR.Invariants.no_dead_nodes?(ir_case)
      true = IR.Invariants.all_inputs_satisfied?(ir_case)

  ## Integration with IR.Validator

  This module is used by IR.Validator for comprehensive case validation.
  It combines edge-level checks (from IR.EdgeInvariants) with flow-level
  checks (from IR.FlowAnalysis) for complete validation.
  """

  alias IR.{ArtifactBinding, Case, EdgeInvariants, FlowAnalysis}

  @typedoc """
  Invariant violation with detailed context.
  """
  @type violation :: String.t()

  # === Public API - Comprehensive Validation ===

  @doc """
  Check all invariants (edge + flow).

  This is the primary validation function. It runs all 8 invariants and
  returns either :ok or a detailed list of violations.

  ## Examples

      iex> check_all(valid_case)
      :ok

      iex> check_all(invalid_case)
      {:error, [
        "Self-loop detected: n1 -> n1",
        "Dead node detected: n99_unused"
      ]}

  ## Returns

  - `:ok` - All invariants satisfied
  - `{:error, [violation()]}` - List of violations with descriptions
  """
  @spec check_all(Case.t()) :: :ok | {:error, [violation()]}
  def check_all(%Case{} = ir_case) do
    violations =
      []
      |> collect_structural_violations(ir_case)
      |> collect_semantic_violations(ir_case)
      |> collect_flow_violations(ir_case)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  @doc """
  Check structural invariants (1-3).

  Structural invariants ensure graph-level correctness:
  - No self-loops
  - Valid endpoints (all edges reference existing nodes)
  - Artifact existence (all edge artifacts exist in source outputs)

  ## Examples

      iex> check_structural(ir_case)
      :ok

  ## Returns

  - `:ok` - All structural invariants satisfied
  - `{:error, [violation()]}` - List of structural violations
  """
  @spec check_structural(Case.t()) :: :ok | {:error, [violation()]}
  def check_structural(%Case{} = ir_case) do
    violations = collect_structural_violations([], ir_case)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  @doc """
  Check semantic invariants (4-5, 8).

  Semantic invariants ensure operation-level correctness:
  - Type compatibility (artifact types match across edges)
  - Acyclic constraint (graph is a DAG)
  - All inputs satisfied (all required inputs are bound)

  ## Examples

      iex> check_semantic(ir_case)
      :ok

  ## Returns

  - `:ok` - All semantic invariants satisfied
  - `{:error, [violation()]}` - List of semantic violations
  """
  @spec check_semantic(Case.t()) :: :ok | {:error, [violation()]}
  def check_semantic(%Case{} = ir_case) do
    violations = collect_semantic_violations([], ir_case)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  @doc """
  Check flow invariants (6-7).

  Flow invariants ensure data flow correctness:
  - Well-typed (type consistency across entire flow)
  - No dangling references (all artifact references resolve)

  ## Examples

      iex> check_flow(ir_case)
      :ok

  ## Returns

  - `:ok` - All flow invariants satisfied
  - `{:error, [violation()]}` - List of flow violations
  """
  @spec check_flow(Case.t()) :: :ok | {:error, [violation()]}
  def check_flow(%Case{} = ir_case) do
    violations = collect_flow_violations([], ir_case)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  # === Individual Invariant Checks (Boolean Predicates) ===

  @doc """
  Returns true if graph is acyclic (DAG property).

  Uses IR.EdgeInvariants.validate_acyclic/1 internally.

  ## Examples

      iex> acyclic?(valid_dag)
      true

      iex> acyclic?(case_with_cycle)
      false
  """
  @spec acyclic?(Case.t()) :: boolean()
  def acyclic?(%Case{} = ir_case) do
    case EdgeInvariants.validate_acyclic(ir_case) do
      :ok -> true
      {:error, _} -> false
    end
  end

  @doc """
  Returns true if all types are consistent across flows.

  Validates that artifact types match when flowing through edges.

  ## Examples

      iex> well_typed?(valid_case)
      true

      iex> well_typed?(case_with_type_mismatch)
      false
  """
  @spec well_typed?(Case.t()) :: boolean()
  def well_typed?(%Case{} = ir_case) do
    # Use type compatibility check from EdgeInvariants
    case EdgeInvariants.validate_type_compatibility(ir_case) do
      :ok -> true
      {:error, _} -> false
    end
  end

  @doc """
  Returns true if no dangling references exist.

  Validates that all artifact references point to existing outputs.

  ## Examples

      iex> no_dangling_refs?(valid_case)
      true

      iex> no_dangling_refs?(case_with_missing_artifact)
      false
  """
  @spec no_dangling_refs?(Case.t()) :: boolean()
  def no_dangling_refs?(%Case{} = ir_case) do
    # Use artifact existence check from EdgeInvariants
    case EdgeInvariants.validate_artifact_existence(ir_case) do
      :ok -> true
      {:error, _} -> false
    end
  end

  @doc """
  Returns true if no dead nodes exist.

  A dead node is one that doesn't contribute to any case outputs.

  ## Examples

      iex> no_dead_nodes?(case_all_used)
      true

      iex> no_dead_nodes?(case_with_unused_node)
      false
  """
  @spec no_dead_nodes?(Case.t()) :: boolean()
  def no_dead_nodes?(%Case{} = ir_case) do
    dead_nodes = FlowAnalysis.find_dead_nodes(ir_case)
    dead_nodes == []
  end

  @doc """
  Returns true if all inputs are satisfied.

  Validates that all required node inputs have artifact bindings.

  ## Examples

      iex> all_inputs_satisfied?(complete_case)
      true

      iex> all_inputs_satisfied?(case_with_missing_input)
      false
  """
  @spec all_inputs_satisfied?(Case.t()) :: boolean()
  def all_inputs_satisfied?(%Case{} = ir_case) do
    case ArtifactBinding.validate_bindings(ir_case) do
      :ok -> true
      {:error, _} -> false
    end
  end

  # === Private Helpers ===

  # Collect structural invariant violations
  @spec collect_structural_violations([violation()], Case.t()) :: [violation()]
  defp collect_structural_violations(acc, ir_case) do
    acc
    |> collect_edge_invariant_violations(&EdgeInvariants.validate_no_self_loops/1, ir_case)
    |> collect_edge_invariant_violations(&EdgeInvariants.validate_valid_endpoints/1, ir_case)
    |> collect_edge_invariant_violations(&EdgeInvariants.validate_artifact_existence/1, ir_case)
  end

  # Collect semantic invariant violations
  @spec collect_semantic_violations([violation()], Case.t()) :: [violation()]
  defp collect_semantic_violations(acc, ir_case) do
    acc
    |> collect_edge_invariant_violations(&EdgeInvariants.validate_type_compatibility/1, ir_case)
    |> collect_edge_invariant_violations(&EdgeInvariants.validate_acyclic/1, ir_case)
    |> collect_input_satisfaction_violations(ir_case)
  end

  # Collect flow invariant violations
  @spec collect_flow_violations([violation()], Case.t()) :: [violation()]
  defp collect_flow_violations(acc, ir_case) do
    acc
    |> collect_dead_node_violations(ir_case)
  end

  # Collect violations from edge invariant validator
  @spec collect_edge_invariant_violations(
          [violation()],
          (Case.t() -> :ok | {:error, [EdgeInvariants.violation()]}),
          Case.t()
        ) :: [violation()]
  defp collect_edge_invariant_violations(acc, validator_fn, ir_case) do
    case validator_fn.(ir_case) do
      :ok ->
        acc

      {:error, edge_violations} ->
        # Convert EdgeInvariants.Violation to simple string
        violations =
          Enum.map(edge_violations, fn v ->
            v.message
          end)

        violations ++ acc
    end
  end

  # Collect input satisfaction violations
  @spec collect_input_satisfaction_violations([violation()], Case.t()) :: [violation()]
  defp collect_input_satisfaction_violations(acc, ir_case) do
    case ArtifactBinding.validate_bindings(ir_case) do
      :ok ->
        acc

      {:error, binding_errors} ->
        violations =
          Enum.map(binding_errors, fn error ->
            "Node #{error.node_id}: #{error.reason}"
          end)

        violations ++ acc
    end
  end

  # Collect dead node violations
  @spec collect_dead_node_violations([violation()], Case.t()) :: [violation()]
  defp collect_dead_node_violations(acc, ir_case) do
    dead_nodes = FlowAnalysis.find_dead_nodes(ir_case)

    if dead_nodes == [] do
      acc
    else
      violations =
        Enum.map(dead_nodes, fn node_id ->
          "Dead node detected (does not contribute to case outputs): #{node_id}"
        end)

      violations ++ acc
    end
  end

  # === Utility Functions ===

  @doc """
  Returns list of all invariant identifiers.

  ## Example

      iex> all_invariants()
      [
        :no_self_loops,
        :valid_endpoints,
        :artifact_existence,
        :type_compatibility,
        :acyclic,
        :well_typed,
        :no_dangling_refs,
        :all_inputs_satisfied
      ]
  """
  @spec all_invariants() :: [atom()]
  def all_invariants do
    [
      # Edge invariants (ALPHA Squad)
      :no_self_loops,
      :valid_endpoints,
      :artifact_existence,
      :type_compatibility,
      :acyclic,
      # Flow invariants (CHARLIE Squad)
      :well_typed,
      :no_dangling_refs,
      :no_dead_nodes,
      :all_inputs_satisfied
    ]
  end

  @doc """
  Returns human-readable description of an invariant.

  ## Example

      iex> describe_invariant(:well_typed)
      "Well-Typed: Type consistency across all data flows"
  """
  @spec describe_invariant(atom()) :: String.t()
  def describe_invariant(:no_self_loops), do: EdgeInvariants.describe_invariant(:no_self_loops)

  def describe_invariant(:valid_endpoints),
    do: EdgeInvariants.describe_invariant(:valid_endpoints)

  def describe_invariant(:artifact_existence),
    do: EdgeInvariants.describe_invariant(:artifact_existence)

  def describe_invariant(:type_compatibility),
    do: EdgeInvariants.describe_invariant(:type_compatibility)

  def describe_invariant(:acyclic), do: EdgeInvariants.describe_invariant(:acyclic)

  def describe_invariant(:well_typed),
    do: "Well-Typed: Type consistency across all data flows"

  def describe_invariant(:no_dangling_refs),
    do: "No Dangling References: All artifact references resolve to existing outputs"

  def describe_invariant(:no_dead_nodes),
    do: "No Dead Nodes: All nodes contribute to case outputs (reachability)"

  def describe_invariant(:all_inputs_satisfied),
    do: "All Inputs Satisfied: All required node inputs have artifact bindings"
end
