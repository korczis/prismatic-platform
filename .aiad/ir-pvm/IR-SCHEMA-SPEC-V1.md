# IR Schema Specification v1.0 - E2E OSINT Pilot

**Date**: 2025-11-14
**Status**: Step 1 Complete - Schema Definition
**Pilot Scenario**: E2E OSINT Investigation Workflow

---

## 0. Scope Definition

**Goal**: Define Intermediate Representation (IR) schema for the E2E OSINT investigation workflow without PVM, runtime, or MCP wrappers. This is a **pure data structure** representing a declarative execution plan.

**Pilot Scenario**: Email/IČO investigation with OSINT collection, IR analysis, and report synthesis.

---

## 1. Pilot Scenario: E2E OSINT Investigation

### Use Case

**Input**: Investigation case identifier (email or IČO)

**Workflow Steps**:

1. **Fetch case data** - Retrieve case from database
2. **OSINT Collection** (3 parallel agents):
   - Email intelligence (breaches, reputation, WHOIS)
   - Multi-engine OSINT (Google, Bing, DuckDuckGo, social profiles)
   - Czech business registry (IČO lookup, company data)
3. **IR Analysis** (2 parallel agents):
   - Risk assessment and scoring
   - Identity verification and correlation
4. **Report synthesis** - Aggregate all IRResults into coherent report
5. **Export** - Save report to database and generate markdown

**Expected Output**:
- Synthesized EpistemicReport with risk assessment
- Markdown export ready for download
- All artifacts stored in database

### Why This Pilot

✅ **Already implemented** - Real schemas, agents, and E2E test exist
✅ **Multi-phase workflow** - OSINT collection → Analysis → Synthesis
✅ **Parallel execution** - Multiple agents run concurrently
✅ **Real complexity** - Error handling, timeouts, retries
✅ **Production-ready** - Used in actual investigations

---

## 2. Conceptual Model

### Core Entities

**Case**: Complete investigation workflow (DAG of nodes and edges)

**Node**: Single execution step with:
- **Kind**: Type of operation (input, transform, side_effect, aggregate, decision)
- **Op**: Symbolic operation name (e.g., `fetch_case_data`, `osint_email_intelligence`)
- **Inputs**: List of artifact dependencies from other nodes
- **Outputs**: List of artifacts produced by this node
- **Constraints**: Execution requirements (required, max_retries, timeout_ms, idempotent)
- **Guards**: Conditional execution and failure handling
- **Tags**: MCP server associations and capabilities

**Edge**: Dependency and data flow between nodes:
- **From/To**: Source and destination node IDs
- **Artifacts**: Data artifacts flowing through this edge
- **Kind**: `data` (dataflow) or `control` (sequencing only)
- **Conditions**: Optional predicates for conditional edges

**Artifact**: Named data value produced by a node and consumed by others:
- **Name**: Unique identifier within the case (e.g., `email_breaches`, `risk_score`)
- **Type**: Data type (text, json, id, score, boolean)
- **Schema**: Optional JSON Schema or struct reference for validation

**Constraints**: Execution requirements for a node:
- **required**: Boolean - node must complete successfully
- **max_retries**: Integer - maximum retry attempts on failure
- **timeout_ms**: Integer - maximum execution time
- **idempotent**: Boolean - safe to retry without side effects

**Guards**: Conditional execution and failure handling:
- **condition**: Predicate or tag for conditional execution
- **on_fail**: Failure action (skip_node, fail_case, fallback_node:<id>)

---

## 3. IR Schema Structure

### JSON-Like Schema

```jsonc
{
  // === Case Metadata ===
  "case_id": "string (UUID or unique identifier)",
  "version": "semver (e.g., 1.0.0)",
  "created_at": "iso_datetime",
  "pilot_scenario": "e2e_osint_investigation_v1",

  "metadata": {
    "author": "llm | human",
    "source": "epistemic-run | manual | imported",
    "tags": ["osint", "investigation", "pilot"]
  },

  // === Execution Graph ===
  "nodes": [
    {
      "id": "node_id (unique within case)",
      "kind": "input | transform | side_effect | decision | aggregate",
      "name": "human_friendly_name",
      "description": "optional explanation",
      "op": "symbolic_operation_name",

      "params": {
        // Node-specific parameters (e.g., email_address, ico_number)
        "key": "value"
      },

      "inputs": [
        {
          "from": "node_id_or_external",
          "artifact": "artifact_name"
        }
      ],

      "outputs": [
        {
          "artifact": "artifact_name",
          "type": "text | json | id | score | boolean | embedding",
          "schema": "optional_uri_or_json_schema"
        }
      ],

      "constraints": {
        "required": true,
        "max_retries": 2,
        "timeout_ms": 30000,
        "idempotent": true
      },

      "guards": [
        {
          "condition": "expression_or_tag",
          "on_fail": "skip_node | fail_case | fallback_node:<id>"
        }
      ],

      "tags": [
        "mcp:email_intelligence",
        "agent:email-intelligence-specialist",
        "capability:breach_detection"
      ]
    }
  ],

  // === Dataflow Edges ===
  "edges": [
    {
      "from": "source_node_id",
      "to": "destination_node_id",
      "artifacts": ["artifact_name_1", "artifact_name_2"],
      "kind": "data | control",
      "conditions": ["optional_predicate_tag"]
    }
  ],

  // === Case Outputs ===
  "outputs": [
    {
      "from": "node_id",
      "artifact": "artifact_name",
      "as": "output_alias (e.g., final_report, risk_score)"
    }
  ]
}
```

### Key Principles

**`op` is declarative**: Describes *what* to do, not *how* to execute
**Inputs/Outputs are symbolic**: Reference artifacts by name, not concrete values
**Tags bridge to runtime**: Connect IR nodes to MCP servers and agent capabilities
**Constraints are static**: Can be validated before execution

---

## 4. Node Types for E2E OSINT Workflow

### Input Nodes

**Purpose**: Fetch external data or initial case information

**Operations**:
- `fetch_case_data` - Retrieve case from database
- `fetch_external_api` - Call external API

**Example**:
```jsonc
{
  "id": "n1_fetch_case",
  "kind": "input",
  "op": "fetch_case_data",
  "params": { "case_id": "{{input.case_id}}" },
  "outputs": [
    { "artifact": "case_identifier", "type": "text" },
    { "artifact": "identifier_type", "type": "text" }
  ]
}
```

### Transform Nodes

**Purpose**: Process data through agents or functions (no side effects)

**Operations** (OSINT Collection):
- `osint_email_intelligence` - Fetch email breaches, reputation, WHOIS
- `osint_engines_search` - Multi-engine OSINT (Google, Bing, etc.)
- `osint_czech_business` - Czech business registry lookup

**Operations** (IR Analysis):
- `analyze_risk` - Calculate risk score and factors
- `analyze_identity` - Verify identity across sources

**Example**:
```jsonc
{
  "id": "n2_email_intelligence",
  "kind": "transform",
  "op": "osint_email_intelligence",
  "params": { "check_breaches": true, "check_reputation": true },
  "inputs": [
    { "from": "n1_fetch_case", "artifact": "case_identifier" }
  ],
  "outputs": [
    { "artifact": "email_breaches", "type": "json" },
    { "artifact": "email_reputation", "type": "json" },
    { "artifact": "whois_data", "type": "json" }
  ],
  "constraints": {
    "required": true,
    "max_retries": 2,
    "timeout_ms": 30000
  },
  "tags": ["agent:email-intelligence-specialist", "mcp:haveibeenpwned"]
}
```

### Aggregate Nodes

**Purpose**: Combine multiple inputs into unified output

**Operations**:
- `synthesize_report` - Aggregate all IRResults into EpistemicReport
- `merge_osint_results` - Combine OSINT data from multiple sources

**Example**:
```jsonc
{
  "id": "n7_synthesize_report",
  "kind": "aggregate",
  "op": "synthesize_report",
  "params": { "format": "epistemic_report" },
  "inputs": [
    { "from": "n2_email_intelligence", "artifact": "email_breaches" },
    { "from": "n3_osint_engines", "artifact": "social_profiles" },
    { "from": "n4_czech_business", "artifact": "business_data" },
    { "from": "n5_risk_analysis", "artifact": "risk_assessment" },
    { "from": "n6_identity_analysis", "artifact": "identity_verification" }
  ],
  "outputs": [
    { "artifact": "epistemic_report", "type": "json" }
  ],
  "constraints": {
    "required": true,
    "max_retries": 1,
    "timeout_ms": 10000
  },
  "tags": ["report:synthesis"]
}
```

### Side Effect Nodes

**Purpose**: Persist data or trigger external actions

**Operations**:
- `save_report` - Write EpistemicReport to database
- `export_markdown` - Generate markdown file
- `index_search` - Add to Meilisearch index

**Example**:
```jsonc
{
  "id": "n8_save_report",
  "kind": "side_effect",
  "op": "save_report",
  "params": { "table": "epistemic_reports" },
  "inputs": [
    { "from": "n7_synthesize_report", "artifact": "epistemic_report" }
  ],
  "outputs": [
    { "artifact": "report_id", "type": "id" }
  ],
  "constraints": {
    "required": true,
    "max_retries": 2,
    "timeout_ms": 5000,
    "idempotent": true
  },
  "tags": ["db:write", "storage:ecto"]
}
```

### Decision Nodes (Optional - Not in MVP)

**Purpose**: Branch execution based on conditions

**Operations**:
- `check_risk_threshold` - Branch on risk level
- `validate_data_quality` - Branch on confidence score

**Example**:
```jsonc
{
  "id": "n9_risk_decision",
  "kind": "decision",
  "op": "check_risk_threshold",
  "params": { "threshold": 0.7 },
  "inputs": [
    { "from": "n5_risk_analysis", "artifact": "risk_score" }
  ],
  "outputs": [
    { "artifact": "high_risk", "type": "boolean" }
  ],
  "guards": [
    {
      "condition": "risk_score >= threshold",
      "on_fail": "skip_node:n10_alert"
    }
  ]
}
```

---

## 5. Concrete IR Instance for E2E OSINT Pilot

### Full IR Example (Simplified)

```jsonc
{
  "case_id": "ir-case-2025-11-14-0001",
  "version": "1.0.0",
  "created_at": "2025-11-14T10:00:00.000Z",
  "pilot_scenario": "e2e_osint_investigation_v1",

  "metadata": {
    "author": "llm",
    "source": "epistemic-run",
    "tags": ["osint", "email-investigation", "pilot"]
  },

  "nodes": [
    // === INPUT: Fetch Case Data ===
    {
      "id": "n1_fetch_case",
      "kind": "input",
      "name": "Fetch investigation case data",
      "op": "fetch_case_data",
      "params": { "case_id": "{{input.case_id}}" },
      "inputs": [],
      "outputs": [
        { "artifact": "case_identifier", "type": "text" },
        { "artifact": "identifier_type", "type": "text" }
      ],
      "constraints": { "required": true, "max_retries": 2, "timeout_ms": 5000 },
      "tags": ["db:read", "storage:ecto"]
    },

    // === TRANSFORM: OSINT Collection (3 parallel agents) ===
    {
      "id": "n2_email_intelligence",
      "kind": "transform",
      "name": "Email intelligence (breaches, reputation, WHOIS)",
      "op": "osint_email_intelligence",
      "params": { "check_breaches": true, "check_reputation": true, "check_whois": true },
      "inputs": [
        { "from": "n1_fetch_case", "artifact": "case_identifier" }
      ],
      "outputs": [
        { "artifact": "email_breaches", "type": "json" },
        { "artifact": "email_reputation", "type": "json" },
        { "artifact": "whois_data", "type": "json" }
      ],
      "constraints": { "required": true, "max_retries": 2, "timeout_ms": 30000 },
      "tags": [
        "agent:email-intelligence-specialist",
        "mcp:haveibeenpwned",
        "capability:breach_detection"
      ]
    },

    {
      "id": "n3_osint_engines",
      "kind": "transform",
      "name": "Multi-engine OSINT search",
      "op": "osint_engines_search",
      "params": { "engines": ["google", "bing", "duckduckgo"], "include_social": true },
      "inputs": [
        { "from": "n1_fetch_case", "artifact": "case_identifier" }
      ],
      "outputs": [
        { "artifact": "search_results", "type": "json" },
        { "artifact": "social_profiles", "type": "json" }
      ],
      "constraints": { "required": true, "max_retries": 2, "timeout_ms": 30000 },
      "tags": [
        "agent:osint-engines-specialist",
        "mcp:multi-engine-search",
        "capability:web_search"
      ]
    },

    {
      "id": "n4_czech_business",
      "kind": "transform",
      "name": "Czech business registry lookup",
      "op": "osint_czech_business",
      "params": { "registry": "ares", "include_court_cases": true },
      "inputs": [
        { "from": "n1_fetch_case", "artifact": "case_identifier" }
      ],
      "outputs": [
        { "artifact": "business_data", "type": "json" },
        { "artifact": "court_cases", "type": "json" }
      ],
      "constraints": { "required": false, "max_retries": 2, "timeout_ms": 30000 },
      "guards": [
        {
          "condition": "identifier_type == 'ico'",
          "on_fail": "skip_node"
        }
      ],
      "tags": [
        "agent:czech-business-intelligence-specialist",
        "mcp:ares_api",
        "capability:registry_lookup"
      ]
    },

    // === TRANSFORM: IR Analysis (2 parallel agents) ===
    {
      "id": "n5_risk_analysis",
      "kind": "transform",
      "name": "Risk assessment and scoring",
      "op": "analyze_risk",
      "params": { "include_mitigation": true },
      "inputs": [
        { "from": "n2_email_intelligence", "artifact": "email_breaches" },
        { "from": "n2_email_intelligence", "artifact": "email_reputation" },
        { "from": "n3_osint_engines", "artifact": "search_results" },
        { "from": "n4_czech_business", "artifact": "business_data" }
      ],
      "outputs": [
        { "artifact": "risk_assessment", "type": "json" },
        { "artifact": "risk_score", "type": "score" }
      ],
      "constraints": { "required": true, "max_retries": 1, "timeout_ms": 20000 },
      "tags": [
        "agent:risk-intelligence-commander",
        "capability:risk_analysis"
      ]
    },

    {
      "id": "n6_identity_analysis",
      "kind": "transform",
      "name": "Identity verification and correlation",
      "op": "analyze_identity",
      "params": { "confidence_threshold": 0.8 },
      "inputs": [
        { "from": "n2_email_intelligence", "artifact": "whois_data" },
        { "from": "n3_osint_engines", "artifact": "social_profiles" },
        { "from": "n4_czech_business", "artifact": "business_data" }
      ],
      "outputs": [
        { "artifact": "identity_verification", "type": "json" },
        { "artifact": "identity_confidence", "type": "score" }
      ],
      "constraints": { "required": true, "max_retries": 1, "timeout_ms": 20000 },
      "tags": [
        "agent:identity-intelligence-commander",
        "capability:identity_verification"
      ]
    },

    // === AGGREGATE: Report Synthesis ===
    {
      "id": "n7_synthesize_report",
      "kind": "aggregate",
      "name": "Synthesize epistemic report",
      "op": "synthesize_report",
      "params": { "format": "epistemic_report", "include_evidence": true },
      "inputs": [
        { "from": "n2_email_intelligence", "artifact": "email_breaches" },
        { "from": "n2_email_intelligence", "artifact": "email_reputation" },
        { "from": "n3_osint_engines", "artifact": "social_profiles" },
        { "from": "n4_czech_business", "artifact": "business_data" },
        { "from": "n5_risk_analysis", "artifact": "risk_assessment" },
        { "from": "n6_identity_analysis", "artifact": "identity_verification" }
      ],
      "outputs": [
        { "artifact": "epistemic_report", "type": "json" }
      ],
      "constraints": { "required": true, "max_retries": 1, "timeout_ms": 10000 },
      "tags": ["report:synthesis"]
    },

    // === SIDE EFFECT: Save Report ===
    {
      "id": "n8_save_report",
      "kind": "side_effect",
      "name": "Save report to database",
      "op": "save_report",
      "params": { "table": "epistemic_reports" },
      "inputs": [
        { "from": "n7_synthesize_report", "artifact": "epistemic_report" }
      ],
      "outputs": [
        { "artifact": "report_id", "type": "id" }
      ],
      "constraints": {
        "required": true,
        "max_retries": 2,
        "timeout_ms": 5000,
        "idempotent": true
      },
      "tags": ["db:write", "storage:ecto"]
    },

    // === SIDE EFFECT: Export Markdown ===
    {
      "id": "n9_export_markdown",
      "kind": "side_effect",
      "name": "Generate markdown export",
      "op": "export_markdown",
      "params": { "output_dir": "/tmp/reports" },
      "inputs": [
        { "from": "n7_synthesize_report", "artifact": "epistemic_report" },
        { "from": "n8_save_report", "artifact": "report_id" }
      ],
      "outputs": [
        { "artifact": "markdown_path", "type": "text" }
      ],
      "constraints": {
        "required": false,
        "max_retries": 1,
        "timeout_ms": 3000
      },
      "tags": ["export:markdown"]
    }
  ],

  "edges": [
    // INPUT → OSINT Collection (3 parallel paths)
    { "from": "n1_fetch_case", "to": "n2_email_intelligence", "artifacts": ["case_identifier"], "kind": "data" },
    { "from": "n1_fetch_case", "to": "n3_osint_engines", "artifacts": ["case_identifier"], "kind": "data" },
    { "from": "n1_fetch_case", "to": "n4_czech_business", "artifacts": ["case_identifier"], "kind": "data" },

    // OSINT → Risk Analysis (fan-in)
    { "from": "n2_email_intelligence", "to": "n5_risk_analysis", "artifacts": ["email_breaches", "email_reputation"], "kind": "data" },
    { "from": "n3_osint_engines", "to": "n5_risk_analysis", "artifacts": ["search_results"], "kind": "data" },
    { "from": "n4_czech_business", "to": "n5_risk_analysis", "artifacts": ["business_data"], "kind": "data" },

    // OSINT → Identity Analysis (fan-in)
    { "from": "n2_email_intelligence", "to": "n6_identity_analysis", "artifacts": ["whois_data"], "kind": "data" },
    { "from": "n3_osint_engines", "to": "n6_identity_analysis", "artifacts": ["social_profiles"], "kind": "data" },
    { "from": "n4_czech_business", "to": "n6_identity_analysis", "artifacts": ["business_data"], "kind": "data" },

    // All → Report Synthesis (complete fan-in)
    { "from": "n2_email_intelligence", "to": "n7_synthesize_report", "artifacts": ["email_breaches", "email_reputation"], "kind": "data" },
    { "from": "n3_osint_engines", "to": "n7_synthesize_report", "artifacts": ["social_profiles"], "kind": "data" },
    { "from": "n4_czech_business", "to": "n7_synthesize_report", "artifacts": ["business_data"], "kind": "data" },
    { "from": "n5_risk_analysis", "to": "n7_synthesize_report", "artifacts": ["risk_assessment"], "kind": "data" },
    { "from": "n6_identity_analysis", "to": "n7_synthesize_report", "artifacts": ["identity_verification"], "kind": "data" },

    // Report → Side Effects (sequential)
    { "from": "n7_synthesize_report", "to": "n8_save_report", "artifacts": ["epistemic_report"], "kind": "data" },
    { "from": "n7_synthesize_report", "to": "n9_export_markdown", "artifacts": ["epistemic_report"], "kind": "data" },
    { "from": "n8_save_report", "to": "n9_export_markdown", "artifacts": ["report_id"], "kind": "data" }
  ],

  "outputs": [
    { "from": "n7_synthesize_report", "artifact": "epistemic_report", "as": "final_report" },
    { "from": "n8_save_report", "artifact": "report_id", "as": "report_id" },
    { "from": "n9_export_markdown", "artifact": "markdown_path", "as": "markdown_export" }
  ]
}
```

### Execution Flow Visualization

```
n1_fetch_case (INPUT)
    │
    ├─────────────┬─────────────┐
    ↓             ↓             ↓
n2_email      n3_osint     n4_czech
    │             │             │
    │             │             │ (conditional)
    └──────┬──────┴──────┬──────┘
           ↓             ↓
       n5_risk      n6_identity
           │             │
           └──────┬──────┘
                  ↓
          n7_synthesize (AGGREGATE)
                  │
                  ├───────────┐
                  ↓           ↓
            n8_save    n9_export (SIDE EFFECTS)
```

**Parallelism**:
- n2, n3, n4 execute in parallel (OSINT collection)
- n5, n6 execute in parallel after OSINT (IR analysis)
- n8, n9 execute sequentially (side effects with dependency)

---

## 6. Elixir Type Definitions

### Core Types

```elixir
defmodule IR.Case do
  @moduledoc """
  Complete investigation workflow represented as a declarative DAG.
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
end

defmodule IR.Node do
  @moduledoc """
  Single execution step in the workflow graph.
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

  @type kind :: :input | :transform | :side_effect | :decision | :aggregate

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
end

defmodule IR.Edge do
  @moduledoc """
  Dependency and data flow between nodes.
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
end

defmodule IR.ArtifactOutput do
  @moduledoc """
  Named data value produced by a node.
  """

  @enforce_keys [:artifact, :type]
  defstruct [:artifact, :type, :schema]

  @type t :: %__MODULE__{
    artifact: String.t(),
    type: IR.Node.artifact_type(),
    schema: String.t() | nil
  }
end
```

### Validation Helpers

```elixir
defmodule IR.Validator do
  @moduledoc """
  Validation functions for IR correctness and consistency.
  """

  alias IR.{Case, Node, Edge}

  @doc """
  Validate IR case structure and constraints.
  """
  @spec validate(Case.t()) :: :ok | {:error, [String.t()]}
  def validate(%Case{} = ir_case) do
    errors = []
    |> validate_nodes(ir_case.nodes)
    |> validate_edges(ir_case.edges, ir_case.nodes)
    |> validate_outputs(ir_case.outputs, ir_case.nodes)
    |> validate_artifact_flow(ir_case.nodes, ir_case.edges)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  # Validation: All node IDs are unique
  defp validate_nodes(errors, nodes) do
    node_ids = Enum.map(nodes, & &1.id)
    duplicates = node_ids -- Enum.uniq(node_ids)

    if duplicates == [] do
      errors
    else
      ["Duplicate node IDs found: #{inspect(duplicates)}" | errors]
    end
  end

  # Validation: All edges reference existing nodes
  defp validate_edges(errors, edges, nodes) do
    node_ids = MapSet.new(nodes, & &1.id)

    invalid_edges = Enum.filter(edges, fn edge ->
      !MapSet.member?(node_ids, edge.from) || !MapSet.member?(node_ids, edge.to)
    end)

    if invalid_edges == [] do
      errors
    else
      ["Invalid edge references: #{inspect(invalid_edges)}" | errors]
    end
  end

  # Validation: All output references exist
  defp validate_outputs(errors, outputs, nodes) do
    node_artifacts = build_artifact_map(nodes)

    invalid_outputs = Enum.filter(outputs, fn output ->
      case Map.get(node_artifacts, output.from) do
        nil -> true
        artifacts -> !Enum.member?(artifacts, output.artifact)
      end
    end)

    if invalid_outputs == [] do
      errors
    else
      ["Invalid output references: #{inspect(invalid_outputs)}" | errors]
    end
  end

  # Validation: All input artifacts are produced by upstream nodes
  defp validate_artifact_flow(errors, nodes, edges) do
    node_artifacts = build_artifact_map(nodes)

    invalid_inputs = Enum.flat_map(nodes, fn node ->
      Enum.filter(node.inputs, fn input ->
        case input.from do
          "external" -> false  # External inputs are allowed
          node_id ->
            case Map.get(node_artifacts, node_id) do
              nil -> true
              artifacts -> !Enum.member?(artifacts, input.artifact)
            end
        end
      end)
    end)

    if invalid_inputs == [] do
      errors
    else
      ["Invalid artifact flow: #{inspect(invalid_inputs)}" | errors]
    end
  end

  defp build_artifact_map(nodes) do
    Map.new(nodes, fn node ->
      artifacts = Enum.map(node.outputs, & &1.artifact)
      {node.id, artifacts}
    end)
  end
end
```

---

## 7. Acceptance Criteria for Step 1

✅ **Pilot scenario clearly defined**: E2E OSINT investigation workflow (8 steps)

✅ **Stable IR schema exists**:
   - Entities: Case, Node, Edge, Artifact, Constraints, Guards, Outputs
   - Node types: input, transform, side_effect, aggregate, decision
   - Edge types: data, control

✅ **Concrete IR instance for pilot**: Full JSON example with 9 nodes and 17 edges

✅ **Formal validation possible**:
   - All `inputs.from` reference existing nodes (or "external")
   - No duplicate node IDs
   - All edges reference existing nodes
   - All outputs reference existing artifacts
   - Graph has at least one output

✅ **Elixir type definitions exist**: `IR.Case`, `IR.Node`, `IR.Edge`, `IR.Validator`

✅ **No changes to existing modules**: This is pure data structure definition

---

## 8. Next Steps

**Step 2: IR Validator & Invariants**
- Implement graph invariants (acyclicity check)
- Artifact consistency validation
- Guard condition parsing
- Timeout and retry sanity checks

**Step 3: IR → PVM Compiler**
- Convert DAG to linear/semi-linear execution plan
- Handle parallelism and sequencing
- Compile guards into PVM instructions
- Generate error handling code

**Step 4: PVM → CodeExec Integration**
- Execute PVM instructions via runtime
- Map PVM ops to MCP wrappers
- Stream large artifacts efficiently
- Log all operations for audit trail

**Step 5: LLM Integration**
- Prompt engineering for IR generation
- Validation and correction loop
- Metrics: IR validity rate, correction iterations

---

## 9. Implementation Location

### Recommended Module Structure

```
apps/prismatic_ir_pvm/
├── lib/
│   ├── ir/
│   │   ├── case.ex             # IR.Case struct and types
│   │   ├── node.ex             # IR.Node struct and types
│   │   ├── edge.ex             # IR.Edge struct and types
│   │   ├── validator.ex        # IR.Validator functions
│   │   └── examples/
│   │       └── e2e_osint.ex    # Concrete IR instance
│   ├── pvm/
│   │   ├── program.ex          # PVM program structure (Step 2)
│   │   ├── instruction.ex      # PVM instruction types (Step 2)
│   │   └── compiler.ex         # IR → PVM compiler (Step 3)
│   └── runtime/
│       ├── executor.ex         # PVM executor (Step 4)
│       └── mcp_bridge.ex       # MCP integration (Step 4)
└── test/
    ├── ir/
    │   └── validator_test.exs
    └── e2e/
        └── osint_pipeline_test.exs
```

### Integration with Existing Apps

**Investigations Context**: Orchestrates IR execution via `IR.Runtime.Executor`

**MCP Server**: Provides primitives for PVM instruction execution

**Agents**: Consume IRResults and produce new IRResults (via MCP)

---

## 10. Open Questions & Decisions

### Q1: IR Versioning

**Question**: How do we handle IR schema evolution?

**Options**:
1. Semantic versioning in `version` field (1.0.0, 1.1.0, 2.0.0)
2. Schema migration functions (`migrate_1_0_to_1_1/1`)
3. Backward compatibility layer

**Decision**: Start with semantic versioning, add migrations if needed

### Q2: Parallel Execution Semantics

**Question**: How do we represent explicit parallelism in IR?

**Options**:
1. Implicit: No edges between nodes → parallel by default
2. Explicit: Add `parallel_group` field to nodes
3. Inferred: Compiler determines parallelism from DAG

**Decision**: Implicit parallelism (simpler IR, compiler responsibility)

### Q3: Guard Condition Language

**Question**: How complex should guard conditions be?

**Options**:
1. Simple tags: `"identifier_type == 'ico'"`
2. Boolean expressions: `"(risk_score > 0.7) AND (confidence > 0.8)"`
3. Full expression language (dangerous, PVM should handle)

**Decision**: Start with simple tags, defer complex logic to PVM

### Q4: Error Propagation

**Question**: How do errors propagate through the graph?

**Options**:
1. Fail-fast: First error stops entire case
2. Best-effort: Continue with partial results
3. Configurable: Per-node `on_fail` behavior

**Decision**: Best-effort with configurable guards (most flexible)

---

**STATUS**: ✅ STEP 1 COMPLETE - IR SCHEMA DEFINED

**NEXT**: Step 2 - IR Validator & Invariants (acyclicity, consistency, sanity checks)

---

*Document Author*: AI Assistant (Strategic Architecture Specialist)
*Date*: 2025-11-14
*Version*: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
