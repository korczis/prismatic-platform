defmodule IR.Node do
  @moduledoc """
  Single execution step in the workflow graph.

  A Node represents one operation in the DAG. Each node has:
  - **Identity**: Unique ID and human-readable name
  - **Operation**: Symbolic operation name (e.g., "osint_email_intelligence")
  - **Dependencies**: List of input artifacts from other nodes
  - **Outputs**: List of artifacts produced by this node
  - **Constraints**: Execution requirements (required, max_retries, timeout, idempotent)
  - **Guards**: Conditional execution and failure handling
  - **Tags**: MCP server associations and capabilities

  ## Node Kinds

  - `:input` - Fetch external data or initial case information
  - `:transform` - Process data through agents or functions (no side effects)
  - `:side_effect` - Persist data or trigger external actions
  - `:decision` - Branch execution based on conditions
  - `:aggregate` - Combine multiple inputs into unified output
  - `:mcp_call` - Invoke MCP server tool (requires MCP tags)

  ## Example

      %IR.Node{
        id: "n2_email_intelligence",
        kind: :transform,
        name: "Email intelligence (breaches, reputation, WHOIS)",
        op: "osint_email_intelligence",
        params: %{check_breaches: true, check_reputation: true},
        inputs: [%{from: "n1_fetch_case", artifact: "case_identifier"}],
        outputs: [
          %{artifact: "email_breaches", type: :json},
          %{artifact: "email_reputation", type: :json}
        ],
        constraints: %{required: true, max_retries: 2, timeout_ms: 30000},
        tags: ["agent:email-intelligence-specialist", "mcp:haveibeenpwned"]
      }
  """

  @enforce_keys [:id, :kind, :name, :op, :inputs, :outputs, :constraints]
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

  @type kind :: :input | :transform | :side_effect | :decision | :aggregate | :mcp_call

  @type t :: %__MODULE__{
          id: String.t(),
          kind: kind(),
          name: String.t(),
          description: String.t() | nil,
          op: String.t(),
          params: map(),
          inputs: [input_ref()],
          outputs: [output_spec()],
          constraints: constraints(),
          guards: [guard()] | nil,
          tags: [String.t()]
        }

  @type input_ref :: %{
          from: String.t(),
          artifact: String.t()
        }

  @type output_spec :: %{
          artifact: String.t(),
          type: artifact_type(),
          schema: String.t() | nil
        }

  @type artifact_type :: :text | :json | :id | :score | :boolean | :embedding

  @type constraints :: %{
          required: boolean(),
          max_retries: non_neg_integer(),
          timeout_ms: pos_integer(),
          idempotent: boolean() | nil
        }

  @type guard :: %{
          condition: String.t(),
          on_fail: String.t()
        }

  @doc """
  Creates a new IR Node with default values.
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
  Returns true if node is a source node (no dependencies).

  A source node is one that either:
  1. Has explicit external inputs (`from: "external"`), or
  2. Has no inputs at all (empty list)

  Note: Empty input list means the node doesn't depend on other nodes.
  """
  @spec source_node?(t()) :: boolean()
  def source_node?(%__MODULE__{inputs: []}), do: true
  def source_node?(%__MODULE__{inputs: inputs}) do
    Enum.all?(inputs, fn input -> input.from == "external" end)
  end

  @doc """
  Returns true if node is a sink node (no downstream consumers in given edges).
  """
  @spec sink_node?(t(), [IR.Edge.t()]) :: boolean()
  def sink_node?(%__MODULE__{id: id}, edges) do
    !Enum.any?(edges, fn edge -> edge.from == id end)
  end

  @doc """
  Returns list of artifacts produced by this node.
  """
  @spec artifacts(t()) :: [String.t()]
  def artifacts(%__MODULE__{outputs: outputs}) do
    Enum.map(outputs, & &1.artifact)
  end
end
