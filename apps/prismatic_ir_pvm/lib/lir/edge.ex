defmodule LIR.Edge do
  @moduledoc """
  Low-Level IR Edge - Data dependency between nodes.

  LIR.Edge is currently a wrapper around IR.Edge.
  It represents a data flow dependency in the execution graph.

  See `IR.Edge` for detailed documentation.
  """

  defstruct [:from, :to, :artifacts, :kind, :conditions]

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          artifacts: [String.t()],
          kind: :data | :control,
          conditions: [String.t()] | nil
        }

  @doc """
  Creates a new LIR Edge.
  """
  @spec new(keyword()) :: t()
  def new(attrs \\ []) do
    defaults = [kind: :data, conditions: nil]
    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Converts LIR.Edge to IR.Edge.
  """
  @spec to_ir_edge(t()) :: IR.Edge.t()
  def to_ir_edge(%__MODULE__{} = edge) do
    %IR.Edge{
      from: edge.from,
      to: edge.to,
      artifacts: edge.artifacts,
      kind: edge.kind,
      conditions: edge.conditions
    }
  end

  @doc """
  Converts IR.Edge to LIR.Edge.
  """
  @spec from_ir_edge(IR.Edge.t()) :: t()
  def from_ir_edge(%IR.Edge{} = edge) do
    %__MODULE__{
      from: edge.from,
      to: edge.to,
      artifacts: edge.artifacts,
      kind: edge.kind,
      conditions: edge.conditions
    }
  end
end
