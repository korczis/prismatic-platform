defmodule IR.TypeGuards do
  @moduledoc """
  Runtime type guard functions for IR structures.

  This module provides boolean predicates for validating IR structures at runtime.
  Type guards are fast, pure functions that return true/false without side effects.

  ## Usage

      if IR.TypeGuards.valid_node?(node) do
        # Process node
      else
        # Handle invalid node
      end

  ## Design Principles

  - **Fast**: O(1) or O(n) checks only
  - **Pure**: No side effects, deterministic
  - **Boolean**: Always returns true/false
  - **Non-raising**: Never raises exceptions

  For comprehensive validation with detailed error messages, use `IR.Validator`.
  """

  alias IR.{Case, Edge, Node}

  # === Node Type Guards ===

  @doc """
  Returns true if value is a valid IR.Node struct with all required fields.

  Checks:
  - Is %IR.Node{} struct
  - Has non-nil required fields
  - Has valid node_id format
  - Has valid kind
  - Has valid constraints structure

  ## Examples

      iex> valid_node?(%IR.Node{id: "n1_test", kind: :transform, name: "Test", op: "test_op", inputs: [], outputs: [], constraints: %{required: true, max_retries: 0, timeout_ms: 30_000}})
      true

      iex> valid_node?(%{id: "n1_test"})
      false

      iex> valid_node?(nil)
      false
  """
  @spec valid_node?(any()) :: boolean()
  def valid_node?(%Node{} = node) do
    valid_node_id?(node.id) and
      valid_node_kind?(node.kind) and
      valid_node_name?(node.name) and
      valid_operation?(node.op) and
      is_list(node.inputs) and
      is_list(node.outputs) and
      valid_constraints?(node.constraints) and
      valid_tags?(node.tags)
  end

  def valid_node?(_), do: false

  @doc """
  Returns true if node_id matches expected format: `n<number>_<name>`.

  ## Examples

      iex> valid_node_id?("n1_fetch_case")
      true

      iex> valid_node_id?("n42_email_intelligence")
      true

      iex> valid_node_id?("invalid")
      false

      iex> valid_node_id?("")
      false
  """
  @spec valid_node_id?(any()) :: boolean()
  def valid_node_id?(id) when is_binary(id) do
    Regex.match?(~r/^n[0-9]+_[a-z_]+$/, id)
  end

  def valid_node_id?(_), do: false

  @doc """
  Returns true if node kind is valid.

  Valid kinds: :input, :transform, :side_effect, :decision, :aggregate, :mcp_call
  """
  @spec valid_node_kind?(any()) :: boolean()
  def valid_node_kind?(kind) when kind in [:input, :transform, :side_effect, :decision, :aggregate, :mcp_call], do: true
  def valid_node_kind?(_), do: false

  @doc """
  Returns true if node name is a non-empty string.
  """
  @spec valid_node_name?(any()) :: boolean()
  def valid_node_name?(name) when is_binary(name) and byte_size(name) > 0, do: true
  def valid_node_name?(_), do: false

  @doc """
  Returns true if operation is a non-empty string.
  """
  @spec valid_operation?(any()) :: boolean()
  def valid_operation?(op) when is_binary(op) and byte_size(op) > 0, do: true
  def valid_operation?(_), do: false

  @doc """
  Returns true if artifact name is a non-empty string.

  ## Examples

      iex> valid_artifact_name?("case_identifier")
      true

      iex> valid_artifact_name?("email_breaches")
      true

      iex> valid_artifact_name?("")
      false

      iex> valid_artifact_name?(nil)
      false
  """
  @spec valid_artifact_name?(any()) :: boolean()
  def valid_artifact_name?(name) when is_binary(name) and byte_size(name) > 0, do: true
  def valid_artifact_name?(_), do: false

  @doc """
  Returns true if constraints map has all required fields with valid values.

  Required fields:
  - required: boolean
  - max_retries: 0..10
  - timeout_ms: 1_000..600_000
  - idempotent: boolean | nil (optional)
  """
  @spec valid_constraints?(any()) :: boolean()
  def valid_constraints?(%{required: required, max_retries: retries, timeout_ms: timeout} = constraints)
      when is_boolean(required) and is_integer(retries) and retries >= 0 and retries <= 10 and
             is_integer(timeout) and timeout >= 1_000 and timeout <= 600_000 do
    # Check optional idempotent field
    case Map.get(constraints, :idempotent) do
      nil -> true
      value when is_boolean(value) -> true
      _ -> false
    end
  end

  def valid_constraints?(_), do: false

  @doc """
  Returns true if tags is a list of non-empty strings.
  """
  @spec valid_tags?(any()) :: boolean()
  def valid_tags?(tags) when is_list(tags) do
    Enum.all?(tags, &valid_node_tag?/1)
  end

  def valid_tags?(_), do: false

  @doc """
  Returns true if tag is a non-empty string.
  """
  @spec valid_node_tag?(any()) :: boolean()
  def valid_node_tag?(tag) when is_binary(tag) and byte_size(tag) > 0, do: true
  def valid_node_tag?(_), do: false

  # === Edge Type Guards ===

  @doc """
  Returns true if value is a valid IR.Edge struct with all required fields.

  Checks:
  - Is %IR.Edge{} struct
  - Has non-nil required fields
  - Has valid edge kind
  - Artifacts list is valid
  - No self-loop (from != to)

  ## Examples

      iex> valid_edge?(%IR.Edge{from: "n1_source", to: "n2_dest", artifacts: ["data"], kind: :data})
      true

      iex> valid_edge?(%IR.Edge{from: "n1_source", to: "n1_source", artifacts: [], kind: :data})
      false  # self-loop

      iex> valid_edge?(%{from: "n1"})
      false
  """
  @spec valid_edge?(any()) :: boolean()
  def valid_edge?(%Edge{} = edge) do
    valid_node_id?(edge.from) and
      valid_node_id?(edge.to) and
      edge.from != edge.to and
      # No self-loops
      valid_edge_kind?(edge.kind) and
      is_list(edge.artifacts) and
      valid_conditions?(edge.conditions)
  end

  def valid_edge?(_), do: false

  @doc """
  Returns true if edge kind is valid.

  Valid kinds: :data, :control
  """
  @spec valid_edge_kind?(any()) :: boolean()
  def valid_edge_kind?(kind) when kind in [:data, :control], do: true
  def valid_edge_kind?(_), do: false

  @doc """
  Returns true if conditions is nil or a list of non-empty strings.
  """
  @spec valid_conditions?(any()) :: boolean()
  def valid_conditions?(nil), do: true
  def valid_conditions?([]), do: true

  def valid_conditions?(conditions) when is_list(conditions) do
    Enum.all?(conditions, fn
      cond_str when is_binary(cond_str) and byte_size(cond_str) > 0 -> true
      _ -> false
    end)
  end

  def valid_conditions?(_), do: false

  # === Case Type Guards ===

  @doc """
  Returns true if value is a valid IR.Case struct with all required fields.

  Checks:
  - Is %IR.Case{} struct
  - Has non-nil required fields
  - Has valid case_id format
  - Has valid version format (semver)
  - Has valid pilot_scenario

  Note: This does NOT validate graph structure (edges, nodes, artifacts).
  For comprehensive validation, use `IR.Validator.validate_comprehensive/1`.

  ## Examples

      iex> valid_case?(%IR.Case{case_id: "ir-case-2025-11-14-0001", version: "1.0.0", pilot_scenario: "test", nodes: [], edges: [], outputs: [], created_at: DateTime.utc_now() |> DateTime.truncate(:second)})
      true

      iex> valid_case?(%{case_id: "test"})
      false
  """
  @spec valid_case?(any()) :: boolean()
  def valid_case?(%Case{} = ir_case) do
    valid_case_id?(ir_case.case_id) and
      valid_version?(ir_case.version) and
      valid_pilot_scenario?(ir_case.pilot_scenario) and
      is_list(ir_case.nodes) and
      is_list(ir_case.edges) and
      is_list(ir_case.outputs) and
      valid_created_at?(ir_case.created_at)
  end

  def valid_case?(_), do: false

  @doc """
  Returns true if case_id is a non-empty string.

  Recommended format: `"ir-case-YYYY-MM-DD-<sequence>"`
  """
  @spec valid_case_id?(any()) :: boolean()
  def valid_case_id?(case_id) when is_binary(case_id) and byte_size(case_id) > 0, do: true
  def valid_case_id?(_), do: false

  @doc """
  Returns true if version string matches semver format.

  Format: `"<major>.<minor>.<patch>"`

  ## Examples

      iex> valid_version?("1.0.0")
      true

      iex> valid_version?("2.1.3")
      true

      iex> valid_version?("1.0")
      false

      iex> valid_version?("invalid")
      false
  """
  @spec valid_version?(any()) :: boolean()
  def valid_version?(version) when is_binary(version) do
    Regex.match?(~r/^[0-9]+\.[0-9]+\.[0-9]+$/, version)
  end

  def valid_version?(_), do: false

  @doc """
  Returns true if pilot_scenario is a non-empty string.
  """
  @spec valid_pilot_scenario?(any()) :: boolean()
  def valid_pilot_scenario?(scenario) when is_binary(scenario) and byte_size(scenario) > 0, do: true
  def valid_pilot_scenario?(_), do: false

  @doc """
  Returns true if created_at is a valid DateTime struct.
  """
  @spec valid_created_at?(any()) :: boolean()
  def valid_created_at?(%DateTime{}), do: true
  def valid_created_at?(_), do: false

  # === Artifact Type Guards ===

  @doc """
  Returns true if artifact type is valid.

  Valid types: :text, :json, :id, :score, :boolean, :embedding
  """
  @spec valid_artifact_type?(any()) :: boolean()
  def valid_artifact_type?(type)
      when type in [:text, :json, :id, :score, :boolean, :embedding],
      do: true

  def valid_artifact_type?(_), do: false

  # === Composite Guards ===

  @doc """
  Returns true if all nodes in list are valid.

  ## Examples

      iex> all_valid_nodes?([%IR.Node{...}, %IR.Node{...}])
      true

      iex> all_valid_nodes?([%IR.Node{...}, %{invalid: true}])
      false
  """
  @spec all_valid_nodes?([any()]) :: boolean()
  def all_valid_nodes?(nodes) when is_list(nodes) do
    Enum.all?(nodes, &valid_node?/1)
  end

  def all_valid_nodes?(_), do: false

  @doc """
  Returns true if all edges in list are valid.
  """
  @spec all_valid_edges?([any()]) :: boolean()
  def all_valid_edges?(edges) when is_list(edges) do
    Enum.all?(edges, &valid_edge?/1)
  end

  def all_valid_edges?(_), do: false
end
