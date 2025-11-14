defmodule IR.Case do
  @moduledoc """
  Complete investigation workflow represented as a declarative DAG.

  An IR Case defines a complete execution plan without specifying implementation details.
  It is a pure data structure that describes WHAT should happen, not HOW it executes.

  ## Structure

  - **case_id**: Unique identifier (UUID)
  - **version**: Semantic version (e.g., "1.0.0")
  - **pilot_scenario**: Scenario identifier (e.g., "e2e_osint_investigation_v1")
  - **metadata**: Additional context (author, source, tags)
  - **nodes**: List of execution steps
  - **edges**: List of dependencies and data flows
  - **outputs**: Final outputs exposed by this case

  ## Example

      %IR.Case{
        case_id: "ir-case-2025-11-14-0001",
        version: "1.0.0",
        pilot_scenario: "e2e_osint_investigation_v1",
        nodes: [node1, node2, ...],
        edges: [edge1, edge2, ...],
        outputs: [output1, output2, ...]
      }
  """

  @enforce_keys [:case_id, :version, :pilot_scenario, :nodes, :edges, :outputs]
  defstruct [
    :case_id,
    :version,
    :created_at,
    :pilot_scenario,
    :metadata,
    :nodes,
    :edges,
    :outputs
  ]

  @type t :: %__MODULE__{
          case_id: String.t(),
          version: String.t(),
          created_at: DateTime.t(),
          pilot_scenario: String.t(),
          metadata: metadata(),
          nodes: [IR.Node.t()],
          edges: [IR.Edge.t()],
          outputs: [output_ref()]
        }

  @type metadata :: %{
          author: :llm | :human,
          source: String.t(),
          tags: [String.t()]
        }

  @type output_ref :: %{
          from: String.t(),
          artifact: String.t(),
          as: String.t()
        }

  @doc """
  Creates a new IR Case with default values.
  """
  @spec new(keyword()) :: t()
  def new(attrs \\ []) do
    struct!(__MODULE__, [created_at: DateTime.utc_now()] ++ attrs)
  end

  @doc """
  Validates IR Case structure.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  def validate(%__MODULE__{} = ir_case) do
    IR.Validator.validate(ir_case)
  end
end
