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
  @doc """
  Executes new.

    iex> LIR.Edge.new(arg_1)
    result

    iex> LIR.Edge.new(arg_2)
    result

    iex> LIR.Edge.new(arg_3)
    result
  """
  def new(attrs \\ []) do
    defaults = [kind: :data, conditions: nil]
    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Converts LIR.Edge to IR.Edge.
  """
  @spec to_ir_edge(t()) :: IR.Edge.t()
  @doc """
  Converts to ir edge.

    iex> LIR.Edge.to_ir_edge(match_1)
    converted_value

    iex> LIR.Edge.to_ir_edge(match_2)
    converted_value

    iex> LIR.Edge.to_ir_edge(match_3)
    converted_value
  """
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
  @doc """
  Creates from ir edge.

    iex> LIR.Edge.from_ir_edge(match_1)
    created_value

    iex> LIR.Edge.from_ir_edge(match_2)
    created_value

    iex> LIR.Edge.from_ir_edge(match_3)
    created_value
  """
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
