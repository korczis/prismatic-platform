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

  # === Type Specifications ===

  @typedoc """
  Node ID format: `n<number>_<snake_case_name>`

  Examples:
  - `"n1_fetch_case"`
  - `"n2_email_intelligence"`
  - `"n10_risk_analysis"`

  Constraints:
  - Must match pattern: `^n[0-9]+_[a-z_]+$`
  - Must be unique within case
  - Must be non-empty
  """
  @type node_id :: String.t()

  @typedoc """
  Node kind determines execution semantics and capabilities.

  - `:input` - Fetch external data or initial case information
  - `:transform` - Process data through agents or functions (pure, no side effects)
  - `:side_effect` - Persist data or trigger external actions (impure)
  - `:decision` - Branch execution based on conditions
  - `:aggregate` - Combine multiple inputs into unified output
  - `:mcp_call` - Invoke MCP server tool (requires MCP tags)
  """
  @type kind :: :input | :transform | :side_effect | :decision | :aggregate | :mcp_call

  @typedoc """
  Human-readable node name.

  Constraints:
  - Must be non-empty string
  - Should be descriptive (recommended: 10-100 characters)
  - Used for display and logging
  """
  @type node_name :: String.t()

  @typedoc """
  Optional detailed description of node's purpose and behavior.

  Constraints:
  - Can be nil
  - Recommended for complex nodes
  - Used for documentation generation
  """
  @type node_description :: String.t() | nil

  @typedoc """
  Symbolic operation name (matches agent or function registry).

  Examples:
  - `"osint_email_intelligence"`
  - `"risk_scoring"`
  - `"save_report"`

  Constraints:
  - Must be non-empty string
  - Must reference registered operation (validated at runtime)
  - Typically snake_case
  """
  @type operation :: String.t()

  @typedoc """
  Operation-specific parameters.

  Constraints:
  - Must be serializable map
  - Keys are typically atoms or strings
  - Values must be JSON-compatible types
  """
  @type params :: %{optional(atom() | String.t()) => term()}

  @typedoc """
  Reference to input artifact from another node.

  Fields:
  - `from` - Source node ID (or "external" for case inputs)
  - `artifact` - Artifact name produced by source node

  Constraints:
  - `from` must reference existing node or be "external"
  - `artifact` must exist in source node's outputs (validated at compile time)
  """
  @type input_ref :: %{
          from: String.t(),
          artifact: artifact_name()
        }

  @typedoc """
  Specification of output artifact produced by node.

  Fields:
  - `artifact` - Unique artifact name within node
  - `type` - Data type for type checking and serialization
  - `schema` - Optional JSON Schema URI for validation

  Constraints:
  - `artifact` must be unique within node's outputs
  - `type` must be valid artifact_type
  - `schema` must be URI if provided
  """
  @type output_spec :: %{
          artifact: artifact_name(),
          type: artifact_type(),
          schema: json_schema_uri() | nil
        }

  @typedoc """
  Artifact name identifier.

  Examples:
  - `"case_identifier"`
  - `"email_breaches"`
  - `"risk_score"`

  Constraints:
  - Must be non-empty string
  - Recommended: snake_case
  - Must be unique within node outputs
  """
  @type artifact_name :: String.t()

  @typedoc """
  Artifact data type for type checking and serialization.

  - `:text` - Plain text string
  - `:json` - JSON-serializable data structure
  - `:id` - Unique identifier (UUID, database ID, etc.)
  - `:score` - Numeric score (integer or float)
  - `:boolean` - True/false value
  - `:embedding` - Vector embedding (list of floats)
  """
  @type artifact_type :: :text | :json | :id | :score | :boolean | :embedding

  @typedoc """
  JSON Schema URI for artifact validation.

  Examples:
  - `"https://example.com/schemas/email-breach.json"`
  - `"urn:prismatic:schemas:risk-score:v1"`

  Constraints:
  - Must be valid URI if provided
  - Schema must be resolvable at validation time
  """
  @type json_schema_uri :: String.t()

  @typedoc """
  Execution constraints for node.

  Fields:
  - `required` - If false, node failure doesn't fail case
  - `max_retries` - Maximum retry attempts on failure (0 = no retries)
  - `timeout_ms` - Maximum execution time in milliseconds
  - `idempotent` - If true, node can be safely retried

  Constraints:
  - `timeout_ms` must be 1000..600_000 (1 second to 10 minutes)
  - `max_retries` must be 0..10
  - `required` must be boolean
  - `idempotent` can be nil (unknown), true, or false
  """
  @type constraints :: %{
          required: boolean(),
          max_retries: 0..10,
          timeout_ms: 1_000..600_000,
          idempotent: boolean() | nil
        }

  @typedoc """
  Guard condition for conditional execution and failure handling.

  Fields:
  - `condition` - Boolean expression evaluated at runtime
  - `on_fail` - Action on guard failure: "skip_node", "fail_case", "fallback_node:<id>"

  Constraints:
  - `condition` must be non-empty expression string
  - `on_fail` must be valid action (validated at compile time)
  - Guard conditions evaluated before node execution
  """
  @type guard :: %{
          condition: String.t(),
          on_fail: guard_action()
        }

  @typedoc """
  Guard failure action.

  - `"skip_node"` - Skip this node, continue case
  - `"fail_case"` - Immediately fail entire case
  - `"fallback_node:<node_id>"` - Execute fallback node instead

  Constraints:
  - Must be one of the above patterns
  - Fallback node must exist if specified
  """
  @type guard_action :: String.t()

  @typedoc """
  Node tag for MCP server binding and capabilities.

  Examples:
  - `"agent:email-intelligence-specialist"`
  - `"mcp:haveibeenpwned"`
  - `"capability:osint"`

  Constraints:
  - Must be non-empty string
  - Recommended format: `"<category>:<value>"`
  - Used for runtime binding and discovery
  """
  @type node_tag :: String.t()

  @typedoc """
  Complete IR Node specification.

  A Node represents a single execution step in the workflow DAG.
  See module documentation for detailed semantics.
  """
  @type t :: %__MODULE__{
          id: node_id(),
          kind: kind(),
          name: node_name(),
          description: node_description(),
          op: operation(),
          params: params(),
          inputs: [input_ref()],
          outputs: [output_spec()],
          constraints: constraints(),
          guards: [guard()] | nil,
          tags: [node_tag()]
        }

  @doc """
  Creates a new IR Node with default values.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> IR.Node.new(arg_1)
    result

    iex> IR.Node.new(arg_2)
    result

    iex> IR.Node.new(arg_3)
    result
  """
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
  @doc """
  Executes artifacts.

    iex> IR.Node.artifacts(%nil{})
    result

    iex> IR.Node.artifacts(%nil{})
    result

    iex> IR.Node.artifacts(%nil{})
    result
  """
  def artifacts(%__MODULE__{outputs: outputs}) do
    Enum.map(outputs, & &1.artifact)
  end
end
