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

  @type kind :: :data | :control

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          artifacts: [String.t()],
          kind: kind(),
          conditions: [String.t()] | nil
        }

  @doc """
  Creates a new IR Edge with default values.
  """
  @spec new(keyword()) :: t()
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
