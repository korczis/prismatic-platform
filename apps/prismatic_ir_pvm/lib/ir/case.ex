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

  # === Type Specifications ===

  @typedoc """
  Unique case identifier.

  Format: `"ir-case-YYYY-MM-DD-<sequence>"`

  Examples:
  - `"ir-case-2025-11-14-0001"`
  - `"ir-case-2025-11-15-0042"`

  Constraints:
  - Must be unique across all cases
  - Recommended to include date for traceability
  - Used for case correlation and audit trails
  """
  @type case_id :: String.t()

  @typedoc """
  Semantic version for case schema.

  Format: `"<major>.<minor>.<patch>"`

  Examples:
  - `"1.0.0"` - Initial version
  - `"1.1.0"` - Added new nodes
  - `"2.0.0"` - Breaking changes to DAG structure

  Constraints:
  - Must follow semantic versioning (semver)
  - Major version bump for breaking changes
  - Minor version bump for backward-compatible additions
  - Patch version bump for bug fixes
  """
  @type version :: String.t()

  @typedoc """
  Pilot scenario identifier.

  Examples:
  - `"e2e_osint_investigation_v1"`
  - `"email_breach_analysis"`
  - `"risk_assessment_pipeline"`

  Constraints:
  - Must be non-empty string
  - Identifies the use case or pilot scenario
  - Used for scenario grouping and analytics
  """
  @type pilot_scenario :: String.t()

  @typedoc """
  Case metadata for provenance and categorization.

  Fields:
  - `author` - Origin: `:llm` (AI-generated) or `:human` (manually crafted)
  - `source` - Source identifier (agent name, user ID, etc.)
  - `tags` - Categorization tags for discovery and filtering

  Constraints:
  - `author` must be :llm or :human
  - `source` must be non-empty string
  - `tags` should be non-empty for discoverability
  """
  @type metadata :: %{
          author: :llm | :human,
          source: String.t(),
          tags: [String.t()]
        }

  @typedoc """
  Output reference for case-level outputs.

  Fields:
  - `from` - Source node ID producing the artifact
  - `artifact` - Artifact name from source node
  - `as` - Exported name for case output (alias)

  Examples:
  - `%{from: "n10_final_report", artifact: "report_json", as: "investigation_result"}`
  - `%{from: "n8_risk_score", artifact: "risk_score", as: "final_risk_score"}`

  Constraints:
  - `from` must reference existing node
  - `artifact` must exist in source node's outputs
  - `as` must be unique across case outputs
  - Case outputs expose internal artifacts to external consumers
  """
  @type output_ref :: %{
          from: String.t(),
          artifact: String.t(),
          as: String.t()
        }

  @typedoc """
  Complete IR Case specification.

  An IR Case defines a complete execution plan as a declarative DAG.
  It is a pure data structure describing WHAT should happen, not HOW.

  Validation requirements:
  - All node IDs unique
  - All edges reference existing nodes
  - No self-loops in edges
  - Graph is acyclic (DAG property)
  - All artifacts flow correctly (outputs -> inputs)
  - All outputs reference existing node artifacts
  - All constraints are reasonable
  - See IR.Validator for comprehensive validation
  """
  @type t :: %__MODULE__{
          case_id: case_id(),
          version: version(),
          created_at: DateTime.t(),
          pilot_scenario: pilot_scenario(),
          metadata: metadata(),
          nodes: [IR.Node.t()],
          edges: [IR.Edge.t()],
          outputs: [output_ref()]
        }

  @doc """
  Creates a new IR Case with default values.
  """
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

    iex> IR.Case.new(arg_1)
    result

    iex> IR.Case.new(arg_2)
    result

    iex> IR.Case.new(arg_3)
    result
  """
  def new(attrs \\ []) do
    struct!(__MODULE__, [created_at: PrismaticStorage.Core.DeterministicIds.compiled_at(attrs)] ++ attrs)
  end

  @doc """
  Validates IR Case structure.
  """
  @spec validate(t()) :: :ok | {:error, [String.t()]}
  @doc """
  Executes validate.

    iex> IR.Case.validate(match_1)
    result

    iex> IR.Case.validate(match_2)
    result

    iex> IR.Case.validate(match_3)
    result
  """
  def validate(%__MODULE__{} = ir_case) do
    IR.Validator.validate(ir_case)
  end
end
# Test
