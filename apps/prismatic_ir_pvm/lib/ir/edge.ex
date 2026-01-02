defmodule IR.Edge do
  @moduledoc """
  Dependency and data flow between nodes.

  An Edge represents a connection between two nodes in the IR graph.
  It specifies:
  - **from/to**: Source and destination node IDs
  - **artifacts**: List of data artifacts flowing through this edge
  - **kind**: Type of edge (`:data` for dataflow, `:control` for sequencing)
  - **conditions**: Optional predicates for conditional edges

  ## Edge Kinds

  - `:data` - Dataflow edge (artifacts flow from source to destination)
  - `:control` - Control-flow edge (sequencing only, no artifacts)

  ## Example

      %IR.Edge{
        from: "n2_email_intelligence",
        to: "n5_risk_analysis",
        artifacts: ["email_breaches", "email_reputation"],
        kind: :data
      }

      %IR.Edge{
        from: "n8_save_report",
        to: "n9_export_markdown",
        artifacts: ["report_id"],
        kind: :data,
        conditions: ["report_saved_successfully"]
      }
  """

  @enforce_keys [:from, :to, :artifacts, :kind]
  defstruct [:from, :to, :artifacts, :kind, :conditions]

  # === Type Specifications ===

  @typedoc """
  Edge kind determines data flow semantics.

  - `:data` - Dataflow edge (artifacts flow from source to destination)
  - `:control` - Control-flow edge (sequencing only, no artifacts)

  Constraints:
  - Data edges must have non-empty artifacts list
  - Control edges may have empty artifacts (pure sequencing)
  """
  @type kind :: :data | :control

  @typedoc """
  Source node ID (producer).

  Constraints:
  - Must reference existing node in case
  - Must not equal `to` (no self-loops)
  - Must be valid node_id format
  """
  @type from_node_id :: String.t()

  @typedoc """
  Destination node ID (consumer).

  Constraints:
  - Must reference existing node in case
  - Must not equal `from` (no self-loops)
  - Must be valid node_id format
  """
  @type to_node_id :: String.t()

  @typedoc """
  List of artifact names flowing through edge.

  Constraints:
  - For :data edges, must be non-empty
  - For :control edges, may be empty
  - All artifacts must exist in source node's outputs
  - All artifacts must be declared in destination node's inputs
  """
  @type artifact_list :: [String.t()]

  @typedoc """
  Optional conditions for conditional edges.

  Examples:
  - `["report_saved_successfully"]`
  - `["risk_score > 0.7", "email_verified"]`

  Constraints:
  - Each condition is a boolean expression string
  - Evaluated at runtime before edge traversal
  - If nil or empty, edge is unconditional
  - All conditions must evaluate to true for edge activation
  """
  @type condition_list :: [String.t()] | nil

  @typedoc """
  Complete IR Edge specification.

  An Edge represents a dependency and data flow between two nodes.
  See module documentation for detailed semantics.

  Invariants (enforced by validator):
  1. No self-loops: `from != to`
  2. Valid endpoints: Both `from` and `to` exist in case
  3. Artifact existence: All artifacts exist in source node outputs
  4. Input declaration: All artifacts declared in destination node inputs
  5. Acyclicity: No cycles in transitive closure
  """
  @type t :: %__MODULE__{
          from: from_node_id(),
          to: to_node_id(),
          artifacts: artifact_list(),
          kind: kind(),
          conditions: condition_list()
        }

  @doc """
  Creates a new IR Edge with default values.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> IR.Edge.new(arg_1)
    result

    iex> IR.Edge.new(arg_2)
    result

    iex> IR.Edge.new(arg_3)
    result
  """
  def new(attrs \\ []) do
    defaults = [conditions: nil]
    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Returns true if edge is unconditional.
  """
  @spec unconditional?(t()) :: boolean()
  def unconditional?(%__MODULE__{conditions: nil}), do: true
  def unconditional?(%__MODULE__{conditions: []}), do: true
  def unconditional?(%__MODULE__{}), do: false

  @doc """
  Returns true if edge is conditional.
  """
  @spec conditional?(t()) :: boolean()
  def conditional?(edge), do: !unconditional?(edge)
end
