defmodule LIR.Edge do
  @moduledoc """
  Low-Level IR Edge - Data dependency between nodes.

  LIR.Edge is currently a wrapper around IR.Edge.
  It represents a data flow dependency in the execution graph.

  See `IR.Edge` for detailed documentation.
  """

  defstruct [:from, :to, :artifact, :required]

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          artifact: String.t(),
          required: boolean()
        }

  @doc """
  Creates a new LIR Edge.
  """
  @spec new(keyword()) :: t()
  def new(attrs \\ []) do
    defaults = [required: true]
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
      artifact: edge.artifact,
      required: edge.required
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
      artifact: edge.artifact,
      required: edge.required
    }
  end
end
