defmodule LIR.Node do
  @moduledoc """
  Low-Level IR Node - Single execution step in the DAG.

  LIR.Node is currently a wrapper around IR.Node with additional metadata.
  It represents an atomic operation in the execution graph.

  See `IR.Node` for detailed documentation.
  """

  # Delegate to IR.Node structure
  defstruct [
    :id,
    :kind,
    :name,
    :description,
    :op,
    :params,
    :inputs,
    :outputs,
    :constraints,
    :guards,
    :tags
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          kind: IR.Node.kind(),
          name: String.t(),
          description: String.t() | nil,
          op: String.t(),
          params: map(),
          inputs: [IR.Node.input_ref()],
          outputs: [IR.Node.output_spec()],
          constraints: IR.Node.constraints(),
          guards: [IR.Node.guard()] | nil,
          tags: [String.t()]
        }

  @doc """
  Creates a new LIR Node.
  """
  @spec new(keyword()) :: t()
  def new(attrs \\ []) do
    defaults = [
      params: %{},
      inputs: [],
      outputs: [],
      constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
      guards: nil,
      tags: []
    ]

    struct!(__MODULE__, defaults ++ attrs)
  end

  @doc """
  Converts LIR.Node to IR.Node.
  """
  @spec to_ir_node(t()) :: IR.Node.t()
  def to_ir_node(%__MODULE__{} = node) do
    %IR.Node{
      id: node.id,
      kind: node.kind,
      name: node.name,
      description: node.description,
      op: node.op,
      params: node.params,
      inputs: node.inputs,
      outputs: node.outputs,
      constraints: node.constraints,
      guards: node.guards,
      tags: node.tags
    }
  end

  @doc """
  Converts IR.Node to LIR.Node.
  """
  @spec from_ir_node(IR.Node.t()) :: t()
  def from_ir_node(%IR.Node{} = node) do
    %__MODULE__{
      id: node.id,
      kind: node.kind,
      name: node.name,
      description: node.description,
      op: node.op,
      params: node.params,
      inputs: node.inputs,
      outputs: node.outputs,
      constraints: node.constraints,
      guards: node.guards,
      tags: node.tags
    }
  end
end
